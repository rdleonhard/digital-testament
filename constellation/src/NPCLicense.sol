// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC721} from "openzeppelin-contracts/token/ERC721/ERC721.sol";
import {Strings} from "openzeppelin-contracts/utils/Strings.sol";
import {Base64} from "openzeppelin-contracts/utils/Base64.sol";
import {ConsentReceipt} from "./ConsentReceipt.sol";

/// @title NPCLicense
/// @notice Time-limited licenses to run a consenting real person's digital
///         agent as a character. Each license is a NOTE: an ERC-721 whose
///         holder is the licensee and which states its own expiration.
///
///         This contract is the consent form in consent/ made executable.
///         Each rule below cites the Part of the Commercial Life Simulation
///         Consent it enforces:
///
///         - Only the person consents (2.1). The steward registers a
///           persona after the person signs; the person receives a
///           soulbound ConsentReceipt and holds every control here.
///         - Nothing personal on-chain (3.1). Only hashes and salted
///           commitments. No names, no handles.
///         - Paid by the day, on gross (9.1). A note's price is held in
///           escrow and earned linearly while the character is live. The
///           platform fee is fixed when the person signs and can never
///           exceed half.
///         - The person sets the price (9.2) and where the money goes
///           (9.3): up to eight payees by percentage, changeable any time.
///         - Withdrawal ends everything in thirty days (11.2). Sales stop
///           at once, every outstanding note ends at the wind-down date,
///           and holders reclaim the unearned days from escrow. Money
///           already earned is never taken back (9.7).
///         - Emergency stop (11.3). The steward can end a persona's notes
///           immediately; the same refund applies.
///         - Consent expires (11.5). No note can outlast the current term,
///           and only the person can renew it.
///         - A representative can only narrow (12.3): pause or withdraw,
///           never resume, re-price, or re-route.
///         - No resale except through channels that bind the new holder
///           and keep paying the person (6.6). Notes move only through
///           registered channels; see CastExchange.
contract NPCLicense is ERC721 {
    enum Source {
        Testament, // compiled from the person's own Digital Corpus
        Inferred // inferred from a public timeline the person proved they own
    }

    struct Registration {
        address participant;
        Source source;
        uint96 pricePerDayWei;
        uint32 maxTermDays;
        uint32 consentDays;
        bytes32 formHash; // sha256 of the consent form text signed
        bytes32 consentCommit; // salted commitment to the signed record
        bytes32 characterCommit; // salted commitment to the character file
        address[] payees;
        uint16[] bps;
    }

    struct Persona {
        address participant;
        address representative;
        Source source;
        bool paused; // by the person or their representative
        bool suspended; // by the steward, pending a complaint
        uint16 feeBps; // fixed at signing
        uint32 maxTermDays;
        uint64 signedAt;
        uint64 consentEnds;
        uint64 withdrawnAt;
        uint64 endsAt; // nonzero once every note must end
        uint96 pricePerDayWei;
        bytes32 formHash;
        bytes32 consentCommit;
        bytes32 characterCommit;
    }

    struct Payee {
        address to;
        uint16 bps;
    }

    struct License {
        uint64 personaId;
        uint64 issuedAt;
        uint64 expiresAt;
        bool revoked;
        bool refunded;
        uint128 paid; // held in escrow, earned by the day
        uint128 released;
        bytes32 termsHash; // Customer terms in force at issuance
    }

    /// @notice The person always receives at least half of gross.
    uint16 public constant MAX_FEE_BPS = 5000;
    /// @notice Share of every resale that goes back to the person's payees.
    uint16 public constant RESALE_BPS = 500;
    uint64 public constant WIND_DOWN = 30 days;
    uint32 public constant MAX_CONSENT_DAYS = 730;
    uint256 public constant MAX_PAYEES = 8;

    ConsentReceipt public immutable receipt;
    address public steward;
    uint16 public feeBps; // applied to personas registered from now on
    bytes32 public customerTermsHash;
    uint256 public nextPersonaId = 1;
    uint256 public nextLicenseId = 1;

    mapping(uint256 => Persona) internal personas;
    mapping(uint256 => License) internal licenses;
    mapping(uint256 => Payee[]) internal _payees;
    mapping(address => uint256) public owed;
    mapping(address => bool) public channels;

    event PersonaRegistered(uint256 indexed personaId, Source source, bytes32 formHash, bytes32 consentCommit);
    event PersonaTerms(uint256 indexed personaId, uint96 pricePerDayWei, uint32 maxTermDays);
    event PersonaPayees(uint256 indexed personaId, address[] payees, uint16[] bps);
    event PersonaPaused(uint256 indexed personaId, bool paused);
    event PersonaSuspended(uint256 indexed personaId, bool suspended);
    event ConsentWithdrawn(uint256 indexed personaId, uint64 endsAt);
    event ConsentRenewed(uint256 indexed personaId, uint64 consentEnds, bytes32 consentCommit);
    event EmergencyStop(uint256 indexed personaId, bytes32 reasonHash);
    event PersonaCharacter(uint256 indexed personaId, bytes32 characterCommit);
    event PersonaRepresentative(uint256 indexed personaId, address representative);
    event LicenseIssued(
        uint256 indexed licenseId, uint256 indexed personaId, address indexed to, uint64 expiresAt, uint256 paid
    );
    event LicenseRevoked(uint256 indexed licenseId, bytes32 reasonHash);
    event Settled(uint256 indexed licenseId, uint256 amount);
    event Refunded(uint256 indexed licenseId, address indexed to, uint256 amount);
    event Royalty(uint256 indexed licenseId, uint256 amount);
    event Claimed(address indexed who, uint256 amount);
    event ChannelSet(address indexed channel, bool allowed);
    event CustomerTermsSet(bytes32 termsHash);
    event FeeSet(uint16 feeBps);
    event StewardSet(address steward);

    error NotSteward();
    error NotParticipant();
    error NotAllowed();
    error NoPersona();
    error Closed();
    error BadTerm();
    error BadLength();
    error BadPayees();
    error PastConsent();
    error WrongPayment();
    error FeeTooHigh();
    error ZeroAddress();
    error NothingOwed();
    error NothingToRefund();
    error NotAChannel();

    modifier onlySteward() {
        if (msg.sender != steward) revert NotSteward();
        _;
    }

    modifier onlyParticipant(uint256 personaId) {
        if (msg.sender != personas[personaId].participant) {
            revert NotParticipant();
        }
        _;
    }

    constructor(uint16 _feeBps, bytes32 _customerTermsHash, ConsentReceipt _receipt)
        ERC721("Testament Cast License", "CAST")
    {
        if (_feeBps > MAX_FEE_BPS) revert FeeTooHigh();
        steward = msg.sender;
        feeBps = _feeBps;
        customerTermsHash = _customerTermsHash;
        receipt = _receipt;
    }

    // -------------------------------------------------------- registration

    /// @notice Record a persona whose consent form has been signed and
    ///         identity-verified off-chain, and mint the person's receipt.
    function registerPersona(Registration calldata r) external onlySteward returns (uint256 personaId) {
        if (r.participant == address(0)) revert ZeroAddress();
        if (r.maxTermDays == 0) revert BadTerm();
        if (r.consentDays == 0 || r.consentDays > MAX_CONSENT_DAYS) {
            revert BadTerm();
        }
        personaId = nextPersonaId++;
        Persona storage p = personas[personaId];
        p.participant = r.participant;
        p.source = r.source;
        p.feeBps = feeBps;
        p.maxTermDays = r.maxTermDays;
        p.signedAt = uint64(block.timestamp);
        p.consentEnds = uint64(block.timestamp + uint256(r.consentDays) * 1 days);
        p.pricePerDayWei = r.pricePerDayWei;
        p.formHash = r.formHash;
        p.consentCommit = r.consentCommit;
        p.characterCommit = r.characterCommit;
        _setPayees(personaId, r.payees, r.bps);
        receipt.mint(r.participant, personaId);
        emit PersonaRegistered(personaId, r.source, r.formHash, r.consentCommit);
        emit PersonaTerms(personaId, r.pricePerDayWei, r.maxTermDays);
    }

    // ------------------------------------------------- the person's rights

    /// @notice Stop new sales. The person can resume; a representative can
    ///         only pause.
    function pause(uint256 personaId, bool on) external {
        Persona storage p = personas[personaId];
        if (msg.sender == p.participant) {
            p.paused = on;
        } else if (on && msg.sender == p.representative && msg.sender != address(0)) {
            p.paused = true;
        } else {
            revert NotAllowed();
        }
        emit PersonaPaused(personaId, p.paused);
    }

    /// @notice Withdraw consent. Sales stop now. Every outstanding note
    ///         ends in thirty days and its holder can reclaim the unearned
    ///         days. This cannot be undone; a new consent is a new persona.
    function withdrawConsent(uint256 personaId) external {
        Persona storage p = personas[personaId];
        if (msg.sender != p.participant && (msg.sender != p.representative || msg.sender == address(0))) {
            revert NotAllowed();
        }
        if (p.withdrawnAt != 0) revert Closed();
        p.withdrawnAt = uint64(block.timestamp);
        _end(personaId, uint64(block.timestamp) + WIND_DOWN);
        emit ConsentWithdrawn(personaId, p.endsAt);
    }

    /// @notice Renew for another term. Only the person; silence is never
    ///         renewal. `consentCommit` commits to the newly signed record.
    function renewConsent(uint256 personaId, uint32 consentDays, bytes32 consentCommit)
        external
        onlyParticipant(personaId)
    {
        Persona storage p = personas[personaId];
        if (p.withdrawnAt != 0 || p.endsAt != 0) revert Closed();
        if (consentDays == 0 || consentDays > MAX_CONSENT_DAYS) revert BadTerm();
        p.consentEnds = uint64(block.timestamp + uint256(consentDays) * 1 days);
        p.consentCommit = consentCommit;
        emit ConsentRenewed(personaId, p.consentEnds, consentCommit);
    }

    function setTerms(uint256 personaId, uint96 pricePerDayWei, uint32 maxTermDays)
        external
        onlyParticipant(personaId)
    {
        if (maxTermDays == 0) revert BadTerm();
        personas[personaId].pricePerDayWei = pricePerDayWei;
        personas[personaId].maxTermDays = maxTermDays;
        emit PersonaTerms(personaId, pricePerDayWei, maxTermDays);
    }

    /// @notice Direct the share: to yourself, to family, to a non-profit,
    ///         to the agent's own wallet, or any mix. Percentages are basis
    ///         points and must total 10000.
    function setPayees(uint256 personaId, address[] calldata payees, uint16[] calldata bps)
        external
        onlyParticipant(personaId)
    {
        _setPayees(personaId, payees, bps);
    }

    function setCharacter(uint256 personaId, bytes32 characterCommit) external onlyParticipant(personaId) {
        personas[personaId].characterCommit = characterCommit;
        emit PersonaCharacter(personaId, characterCommit);
    }

    /// @notice Name the Trusted Representative, who may pause or withdraw
    ///         but can never widen anything.
    function setRepresentative(uint256 personaId, address representative) external onlyParticipant(personaId) {
        personas[personaId].representative = representative;
        emit PersonaRepresentative(personaId, representative);
    }

    // ------------------------------------------------- the steward's limits

    /// @notice Take a persona off sale while a complaint is decided.
    function suspend(uint256 personaId, bool on) external onlySteward {
        if (personas[personaId].participant == address(0)) revert NoPersona();
        personas[personaId].suspended = on;
        emit PersonaSuspended(personaId, on);
    }

    /// @notice Emergency stop: end every note for a persona now. Holders
    ///         reclaim unearned days. `reasonHash` commits to the report.
    function emergencyStop(uint256 personaId, bytes32 reasonHash) external onlySteward {
        if (personas[personaId].participant == address(0)) revert NoPersona();
        _end(personaId, uint64(block.timestamp));
        emit EmergencyStop(personaId, reasonHash);
    }

    /// @notice End one note for the holder's breach. No refund: the unspent
    ///         days go to the person whose terms were broken.
    function revoke(uint256 licenseId, bytes32 reasonHash) external onlySteward {
        _requireOwned(licenseId);
        licenses[licenseId].revoked = true;
        emit LicenseRevoked(licenseId, reasonHash);
    }

    function setChannel(address channel, bool allowed) external onlySteward {
        channels[channel] = allowed;
        emit ChannelSet(channel, allowed);
    }

    function setCustomerTerms(bytes32 termsHash) external onlySteward {
        customerTermsHash = termsHash;
        emit CustomerTermsSet(termsHash);
    }

    /// @notice Applies only to personas registered afterwards. A lower
    ///         share for an existing persona needs that person's fresh
    ///         consent, which means a new registration.
    function setFee(uint16 _feeBps) external onlySteward {
        if (_feeBps > MAX_FEE_BPS) revert FeeTooHigh();
        feeBps = _feeBps;
        emit FeeSet(_feeBps);
    }

    function setSteward(address _steward) external onlySteward {
        if (_steward == address(0)) revert ZeroAddress();
        steward = _steward;
        emit StewardSet(_steward);
    }

    // ---------------------------------------------------------------- views

    /// @notice True while new notes can be issued for this persona.
    function isOpen(uint256 personaId) public view returns (bool) {
        Persona storage p = personas[personaId];
        return
            p.participant != address(0) && !p.paused && !p.suspended && p.endsAt == 0 && block.timestamp < p.consentEnds;
    }

    /// @notice Who holds the rights in a persona, and where its consent stands.
    function personaState(uint256 personaId)
        external
        view
        returns (
            address participant,
            address representative,
            bool paused,
            bool suspended,
            uint64 consentEnds,
            uint64 withdrawnAt,
            uint64 endsAt
        )
    {
        Persona storage p = personas[personaId];
        return (p.participant, p.representative, p.paused, p.suspended, p.consentEnds, p.withdrawnAt, p.endsAt);
    }

    /// @notice The commercial terms the person set, and the fee fixed at signing.
    function personaTerms(uint256 personaId)
        external
        view
        returns (Source source, uint16 fee, uint32 maxTermDays, uint96 pricePerDayWei, bytes32 characterCommit)
    {
        Persona storage p = personas[personaId];
        return (p.source, p.feeBps, p.maxTermDays, p.pricePerDayWei, p.characterCommit);
    }

    function payeesOf(uint256 personaId) external view returns (Payee[] memory) {
        return _payees[personaId];
    }

    /// @notice What the ConsentReceipt prints.
    function receiptCard(uint256 personaId) external view returns (bytes32, bytes32, uint64, uint64, uint8) {
        Persona storage p = personas[personaId];
        uint8 status = p.endsAt != 0 ? 2 : (block.timestamp >= p.consentEnds ? 3 : (p.paused || p.suspended ? 1 : 0));
        return (p.formHash, p.consentCommit, p.signedAt, p.consentEnds, status);
    }

    /// @notice The public face of a note.
    function noteOf(uint256 licenseId)
        external
        view
        returns (uint64 personaId, uint64 issuedAt, uint64 expiresAt, bool revoked, uint256 paid)
    {
        License storage l = licenses[licenseId];
        return (l.personaId, l.issuedAt, l.expiresAt, l.revoked, l.paid);
    }

    /// @notice Hash of the customer terms a note was issued under.
    function termsOf(uint256 licenseId) external view returns (bytes32) {
        return licenses[licenseId].termsHash;
    }

    /// @notice Price of one note for `termDays`.
    function quote(uint256 personaId, uint32 termDays) public view returns (uint256) {
        Persona storage p = personas[personaId];
        if (p.participant == address(0)) revert NoPersona();
        if (termDays == 0 || termDays > p.maxTermDays) revert BadTerm();
        return uint256(p.pricePerDayWei) * termDays;
    }

    /// @notice When a note actually ends: its own expiration, or sooner if
    ///         the person withdrew or the steward stopped the persona.
    function endOf(uint256 licenseId) public view returns (uint64) {
        License storage l = licenses[licenseId];
        uint64 stop = personas[l.personaId].endsAt;
        return stop != 0 && stop < l.expiresAt ? stop : l.expiresAt;
    }

    function isValid(uint256 licenseId) public view returns (bool) {
        return _ownerOf(licenseId) != address(0) && !licenses[licenseId].revoked && block.timestamp < endOf(licenseId);
    }

    /// @notice The current licensee: the holder while the note is live,
    ///         the zero address once it is spent, ended, or revoked.
    function licensee(uint256 licenseId) external view returns (address) {
        return isValid(licenseId) ? _ownerOf(licenseId) : address(0);
    }

    /// @notice How much of a note's price has been earned so far.
    function earned(uint256 licenseId) public view returns (uint256) {
        License storage l = licenses[licenseId];
        if (l.issuedAt == 0) return 0;
        uint256 stop = l.revoked ? l.expiresAt : endOf(licenseId);
        uint256 t = block.timestamp < stop ? block.timestamp : stop;
        return uint256(l.paid) * (t - l.issuedAt) / (l.expiresAt - l.issuedAt);
    }

    /// @notice What the holder gets back if the note was ended early.
    function refundable(uint256 licenseId) public view returns (uint256) {
        License storage l = licenses[licenseId];
        uint64 stop = endOf(licenseId);
        if (l.issuedAt == 0 || l.revoked || l.refunded || stop >= l.expiresAt) {
            return 0;
        }
        return uint256(l.paid) - uint256(l.paid) * (stop - l.issuedAt) / (l.expiresAt - l.issuedAt);
    }

    // ---------------------------------------------------------------- notes

    /// @notice Buy notes in bulk: one per (persona, term) pair, all minted
    ///         to `to`. Pay exactly the sum of the quotes. The money is
    ///         held here and earned by the persona day by day.
    function issue(address to, uint256[] calldata personaIds, uint32[] calldata termDays)
        external
        payable
        returns (uint256 firstId)
    {
        uint256 n = personaIds.length;
        if (n == 0 || n != termDays.length) revert BadLength();
        firstId = nextLicenseId;
        uint256 total;
        for (uint256 i; i < n; ++i) {
            uint256 pid = personaIds[i];
            uint256 price = quote(pid, termDays[i]);
            if (!isOpen(pid)) revert Closed();
            uint64 exp = uint64(block.timestamp + uint256(termDays[i]) * 1 days);
            if (exp > personas[pid].consentEnds) revert PastConsent();
            total += price;
            uint256 id = nextLicenseId++;
            License storage l = licenses[id];
            l.personaId = uint64(pid);
            l.issuedAt = uint64(block.timestamp);
            l.expiresAt = exp;
            l.paid = uint128(price);
            l.termsHash = customerTermsHash;
            _mint(to, id);
            emit LicenseIssued(id, pid, to, exp, price);
        }
        if (msg.value != total) revert WrongPayment();
    }

    /// @notice Move what a note has earned so far out of escrow to the
    ///         person's payees. Anyone may call it.
    function settle(uint256 licenseId) public {
        License storage l = licenses[licenseId];
        uint256 due = earned(licenseId) - l.released;
        if (due == 0) return;
        l.released += uint128(due);
        _pay(l.personaId, due, personas[l.personaId].feeBps);
        emit Settled(licenseId, due);
    }

    function settleMany(uint256[] calldata licenseIds) external {
        for (uint256 i; i < licenseIds.length; ++i) {
            settle(licenseIds[i]);
        }
    }

    /// @notice Return the unearned days of a note that was ended early by
    ///         withdrawal or emergency stop. Credited to the holder.
    function refund(uint256 licenseId) external {
        address holder = _requireOwned(licenseId);
        if (block.timestamp < endOf(licenseId)) revert NothingToRefund();
        uint256 amount = refundable(licenseId);
        if (amount == 0) revert NothingToRefund();
        licenses[licenseId].refunded = true;
        owed[holder] += amount;
        emit Refunded(licenseId, holder, amount);
    }

    /// @notice A channel pays the resale royalty here; it goes to the
    ///         person's payees with no platform fee taken.
    function payRoyalty(uint256 licenseId) external payable {
        _requireOwned(licenseId);
        _pay(licenses[licenseId].personaId, msg.value, 0);
        emit Royalty(licenseId, msg.value);
    }

    function claim() external {
        uint256 amount = owed[msg.sender];
        if (amount == 0) revert NothingOwed();
        owed[msg.sender] = 0;
        (bool ok,) = msg.sender.call{value: amount}("");
        require(ok, "claim failed");
        emit Claimed(msg.sender, amount);
    }

    // ------------------------------------------------------------- internals

    function _end(uint256 personaId, uint64 when) internal {
        Persona storage p = personas[personaId];
        if (p.endsAt == 0 || when < p.endsAt) p.endsAt = when;
    }

    function _setPayees(uint256 personaId, address[] calldata payees, uint16[] calldata bps) internal {
        uint256 n = payees.length;
        if (n == 0 || n > MAX_PAYEES || n != bps.length) revert BadPayees();
        delete _payees[personaId];
        uint256 sum;
        for (uint256 i; i < n; ++i) {
            if (payees[i] == address(0) || bps[i] == 0) revert BadPayees();
            sum += bps[i];
            _payees[personaId].push(Payee(payees[i], bps[i]));
        }
        if (sum != 10_000) revert BadPayees();
        emit PersonaPayees(personaId, payees, bps);
    }

    /// @dev Credits, never pushes: one payee that refuses ETH cannot block
    ///      the others. The last payee takes the rounding dust.
    function _pay(uint256 personaId, uint256 amount, uint256 fee) internal {
        uint256 cut = amount * fee / 10_000;
        owed[steward] += cut;
        uint256 rest = amount - cut;
        Payee[] storage ps = _payees[personaId];
        uint256 left = rest;
        for (uint256 i; i + 1 < ps.length; ++i) {
            uint256 share = rest * ps[i].bps / 10_000;
            owed[ps[i].to] += share;
            left -= share;
        }
        owed[ps[ps.length - 1].to] += left;
    }

    /// @dev Notes move only through registered channels, which bind the
    ///      new holder to the terms and pay the resale royalty, and never
    ///      after consent has been withdrawn.
    function _update(address to, uint256 id, address auth) internal override returns (address from) {
        from = super._update(to, id, auth);
        if (from != address(0) && to != address(0)) {
            if (!channels[msg.sender]) revert NotAChannel();
            // Once the person has withdrawn or been stopped, nothing of
            // theirs is sold again: a winding-down note stays where it is.
            if (personas[licenses[id].personaId].endsAt != 0) revert Closed();
        }
    }

    function tokenURI(uint256 id) public view override returns (string memory) {
        _requireOwned(id);
        License storage l = licenses[id];
        string memory status = l.revoked ? "Revoked" : (block.timestamp < endOf(id) ? "Live" : "Ended");
        bytes memory json = abi.encodePacked(
            '{"name":"Cast License #',
            Strings.toString(id),
            " - Persona #",
            Strings.toString(l.personaId),
            '","description":"License to run a consenting real person\'s digital agent as a character until the end date. ',
            'The holder is the licensee. Subject to the customer terms whose hash is recorded on-chain.",',
            '"attributes":[{"trait_type":"Status","value":"',
            status,
            '"},{"display_type":"date","trait_type":"Ends","value":',
            Strings.toString(endOf(id)),
            "}]}"
        );
        return string(abi.encodePacked("data:application/json;base64,", Base64.encode(json)));
    }
}
