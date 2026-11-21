// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC721} from "openzeppelin-contracts/token/ERC721/ERC721.sol";
import {Strings} from "openzeppelin-contracts/utils/Strings.sol";
import {Base64} from "openzeppelin-contracts/utils/Base64.sol";

/// @title NPCLicense
/// @notice Time-limited licenses to run a real person's digital agent as an
///         NPC. Each license is an ERC-721 that works like a bearer note:
///         whoever holds the token holds the license, and the token itself
///         states when it expires. A world operator checks `licensee(id)`
///         before seating the NPC; after `expiresAt` the note is spent.
///
///         A Persona is registered by the steward only after the real person
///         (or, for a sealed testament, their Digital Executor) has signed
///         the Likeness License off-chain with a verified identity; the hash
///         of that signed record is anchored here as `consentHash`. From then
///         on the persona's *controller* -- not the steward -- sets the
///         price, chooses where the money goes (their own wallet or the
///         agent's), and can withdraw consent to new licenses at any time.
///
///         Payments are credited, not pushed: a bulk purchase of many NPCs
///         can never be blocked by one payee that refuses ETH.
contract NPCLicense is ERC721 {
    enum Source {
        Testament, // compiled from the person's own Digital Corpus (soul file)
        Inferred // inferred from a public timeline the person proved they own
    }

    struct Persona {
        address controller; // the person, or their Digital Executor
        address payee; // the person's wallet or the agent's own wallet
        bool payeeIsAgent;
        bool active; // consent to NEW licenses and renewals
        Source source;
        uint32 maxTermDays;
        uint96 pricePerDayWei;
        bytes32 soulHash; // sha256 of the character file licensed
        bytes32 consentHash; // sha256 of the signed Likeness License record
        string handle; // display handle; sanitized by the steward
    }

    struct License {
        uint64 personaId;
        uint64 issuedAt;
        uint64 expiresAt;
        bool revoked;
        bytes32 termsHash; // Customer License text in force at issuance
    }

    uint16 public constant MAX_FEE_BPS = 2000;

    address public steward;
    uint16 public feeBps;
    bytes32 public customerTermsHash;
    uint256 public nextPersonaId = 1;
    uint256 public nextLicenseId = 1;

    mapping(uint256 => Persona) public personas;
    mapping(uint256 => License) public licenses;
    mapping(address => uint256) public owed;

    event PersonaRegistered(
        uint256 indexed personaId,
        address indexed controller,
        Source source,
        bytes32 soulHash,
        bytes32 consentHash,
        string handle
    );
    event PersonaTerms(
        uint256 indexed personaId, uint96 pricePerDayWei, uint32 maxTermDays
    );
    event PersonaPayee(
        uint256 indexed personaId, address payee, bool payeeIsAgent
    );
    event PersonaActive(uint256 indexed personaId, bool active);
    event PersonaController(uint256 indexed personaId, address controller);
    event PersonaSoul(uint256 indexed personaId, bytes32 soulHash);
    event LicenseIssued(
        uint256 indexed licenseId,
        uint256 indexed personaId,
        address indexed to,
        uint64 expiresAt,
        uint256 paid
    );
    event LicenseRenewed(
        uint256 indexed licenseId, uint64 expiresAt, uint256 paid
    );
    event LicenseRevoked(uint256 indexed licenseId, bytes32 reasonHash);
    event Withdrawn(address indexed who, uint256 amount);
    event CustomerTermsSet(bytes32 termsHash);
    event FeeSet(uint16 feeBps);
    event StewardSet(address steward);

    error NotSteward();
    error NotController();
    error NoPersona();
    error Inactive();
    error BadTerm();
    error BadLength();
    error WrongPayment();
    error Revoked();
    error FeeTooHigh();
    error ZeroAddress();
    error NothingOwed();

    modifier onlySteward() {
        if (msg.sender != steward) revert NotSteward();
        _;
    }

    modifier onlyController(uint256 personaId) {
        if (msg.sender != personas[personaId].controller) {
            revert NotController();
        }
        _;
    }

    constructor(uint16 _feeBps, bytes32 _customerTermsHash)
        ERC721("Testament Cast License", "CAST")
    {
        if (_feeBps > MAX_FEE_BPS) revert FeeTooHigh();
        steward = msg.sender;
        feeBps = _feeBps;
        customerTermsHash = _customerTermsHash;
    }

    // ------------------------------------------------------------ personas

    /// @notice Register a persona whose Likeness License has been signed and
    ///         identity-verified off-chain. `consentHash` anchors that record.
    function registerPersona(
        address controller,
        address payee,
        bool payeeIsAgent,
        Source source,
        uint96 pricePerDayWei,
        uint32 maxTermDays,
        bytes32 soulHash,
        bytes32 consentHash,
        string calldata handle
    ) external onlySteward returns (uint256 personaId) {
        if (controller == address(0) || payee == address(0)) {
            revert ZeroAddress();
        }
        if (maxTermDays == 0) revert BadTerm();
        personaId = nextPersonaId++;
        personas[personaId] = Persona({
            controller: controller,
            payee: payee,
            payeeIsAgent: payeeIsAgent,
            active: true,
            source: source,
            maxTermDays: maxTermDays,
            pricePerDayWei: pricePerDayWei,
            soulHash: soulHash,
            consentHash: consentHash,
            handle: handle
        });
        emit PersonaRegistered(
            personaId, controller, source, soulHash, consentHash, handle
        );
        emit PersonaTerms(personaId, pricePerDayWei, maxTermDays);
        emit PersonaPayee(personaId, payee, payeeIsAgent);
    }

    /// @notice Withdraw (or restore) consent to new licenses and renewals.
    ///         Notes already issued run to their stated expiration.
    function setActive(uint256 personaId, bool active)
        external
        onlyController(personaId)
    {
        personas[personaId].active = active;
        emit PersonaActive(personaId, active);
    }

    /// @notice Route future license fees to the person or to the agent.
    function setPayee(uint256 personaId, address payee, bool payeeIsAgent)
        external
        onlyController(personaId)
    {
        if (payee == address(0)) revert ZeroAddress();
        personas[personaId].payee = payee;
        personas[personaId].payeeIsAgent = payeeIsAgent;
        emit PersonaPayee(personaId, payee, payeeIsAgent);
    }

    function setTerms(
        uint256 personaId,
        uint96 pricePerDayWei,
        uint32 maxTermDays
    ) external onlyController(personaId) {
        if (maxTermDays == 0) revert BadTerm();
        personas[personaId].pricePerDayWei = pricePerDayWei;
        personas[personaId].maxTermDays = maxTermDays;
        emit PersonaTerms(personaId, pricePerDayWei, maxTermDays);
    }

    /// @notice Hand control to a successor (e.g. the Digital Executor).
    function setController(uint256 personaId, address controller)
        external
        onlyController(personaId)
    {
        if (controller == address(0)) revert ZeroAddress();
        personas[personaId].controller = controller;
        emit PersonaController(personaId, controller);
    }

    /// @notice Point the persona at a newer character file (growth rings).
    function setSoul(uint256 personaId, bytes32 soulHash)
        external
        onlyController(personaId)
    {
        personas[personaId].soulHash = soulHash;
        emit PersonaSoul(personaId, soulHash);
    }

    /// @notice Steward takedown: stops new issuance only. The steward can
    ///         never re-activate, re-price, or re-route a persona.
    function suspendPersona(uint256 personaId) external onlySteward {
        if (personas[personaId].controller == address(0)) revert NoPersona();
        personas[personaId].active = false;
        emit PersonaActive(personaId, false);
    }

    // ------------------------------------------------------------ licenses

    /// @notice Price of one license for `termDays`.
    function quote(uint256 personaId, uint32 termDays)
        public
        view
        returns (uint256)
    {
        Persona storage p = personas[personaId];
        if (p.controller == address(0)) revert NoPersona();
        if (termDays == 0 || termDays > p.maxTermDays) revert BadTerm();
        return uint256(p.pricePerDayWei) * termDays;
    }

    /// @notice Buy licenses in bulk: one note per (persona, term) pair,
    ///         all minted to `to`. Pay exactly the sum of the quotes.
    function issue(
        address to,
        uint256[] calldata personaIds,
        uint32[] calldata termDays
    ) external payable returns (uint256 firstId) {
        uint256 n = personaIds.length;
        if (n == 0 || n != termDays.length) revert BadLength();
        firstId = nextLicenseId;
        uint256 total;
        for (uint256 i; i < n; ++i) {
            uint256 pid = personaIds[i];
            uint256 price = quote(pid, termDays[i]);
            Persona storage p = personas[pid];
            if (!p.active) revert Inactive();
            total += price;
            _credit(p.payee, price);
            uint256 id = nextLicenseId++;
            uint64 exp =
                uint64(block.timestamp + uint256(termDays[i]) * 1 days);
            licenses[id] = License({
                personaId: uint64(pid),
                issuedAt: uint64(block.timestamp),
                expiresAt: exp,
                revoked: false,
                termsHash: customerTermsHash
            });
            _mint(to, id);
            emit LicenseIssued(id, pid, to, exp, price);
        }
        if (msg.value != total) revert WrongPayment();
    }

    /// @notice Extend a note. Anyone may pay; the bearer benefits. Requires
    ///         the person's consent to still be in force.
    function renew(uint256 licenseId, uint32 termDays) external payable {
        _requireOwned(licenseId);
        License storage l = licenses[licenseId];
        if (l.revoked) revert Revoked();
        Persona storage p = personas[l.personaId];
        if (!p.active) revert Inactive();
        uint256 price = quote(l.personaId, termDays);
        if (msg.value != price) revert WrongPayment();
        uint64 from = l.expiresAt > block.timestamp
            ? l.expiresAt
            : uint64(block.timestamp);
        l.expiresAt = from + uint64(termDays) * 1 days;
        _credit(p.payee, price);
        emit LicenseRenewed(licenseId, l.expiresAt, price);
    }

    /// @notice Terminate a note for cause under the Customer License.
    ///         `reasonHash` commits to the written notice of breach.
    function revoke(uint256 licenseId, bytes32 reasonHash)
        external
        onlySteward
    {
        _requireOwned(licenseId);
        licenses[licenseId].revoked = true;
        emit LicenseRevoked(licenseId, reasonHash);
    }

    function isValid(uint256 licenseId) public view returns (bool) {
        License storage l = licenses[licenseId];
        return _ownerOf(licenseId) != address(0) && !l.revoked
            && block.timestamp < l.expiresAt;
    }

    /// @notice The current licensee: the bearer while the note is live,
    ///         the zero address once it is spent or revoked.
    function licensee(uint256 licenseId) external view returns (address) {
        return isValid(licenseId) ? _ownerOf(licenseId) : address(0);
    }

    // --------------------------------------------------------------- money

    function _credit(address payee, uint256 amount) internal {
        uint256 fee = amount * feeBps / 10_000;
        owed[steward] += fee;
        owed[payee] += amount - fee;
    }

    function withdraw() external {
        uint256 amount = owed[msg.sender];
        if (amount == 0) revert NothingOwed();
        owed[msg.sender] = 0;
        (bool ok,) = msg.sender.call{value: amount}("");
        require(ok, "withdraw failed");
        emit Withdrawn(msg.sender, amount);
    }

    // ------------------------------------------------------------- steward

    function setCustomerTerms(bytes32 termsHash) external onlySteward {
        customerTermsHash = termsHash;
        emit CustomerTermsSet(termsHash);
    }

    function setFee(uint16 _feeBps) external onlySteward {
        if (_feeBps > MAX_FEE_BPS) revert FeeTooHigh();
        feeBps = _feeBps;
        emit FeeSet(_feeBps);
    }

    /// @dev Fees already credited to the old steward stay withdrawable by it.
    function setSteward(address _steward) external onlySteward {
        if (_steward == address(0)) revert ZeroAddress();
        steward = _steward;
        emit StewardSet(_steward);
    }

    // ------------------------------------------------------------ metadata

    function tokenURI(uint256 id)
        public
        view
        override
        returns (string memory)
    {
        _requireOwned(id);
        License memory l = licenses[id];
        Persona storage p = personas[l.personaId];
        string memory status = l.revoked
            ? "Revoked"
            : (block.timestamp < l.expiresAt ? "Live" : "Expired");
        bytes memory head = abi.encodePacked(
            '{"name":"Cast License #',
            Strings.toString(id),
            " - ",
            p.handle,
            '","description":"Bearer license to run this digital agent as an NPC until the expiration date. ',
            "The holder is the licensee; the license ends when the note expires. ",
            'Subject to the Customer License whose hash is recorded on-chain.",'
        );
        bytes memory attrs = abi.encodePacked(
            '"attributes":[{"trait_type":"Persona","value":"',
            p.handle,
            '"},{"trait_type":"Source","value":"',
            p.source == Source.Testament ? "Testament" : "Inferred",
            '"},{"trait_type":"Status","value":"',
            status,
            '"},{"display_type":"date","trait_type":"Expires","value":',
            Strings.toString(l.expiresAt),
            "}]}"
        );
        return string(
            abi.encodePacked(
                "data:application/json;base64,",
                Base64.encode(abi.encodePacked(head, attrs))
            )
        );
    }
}
