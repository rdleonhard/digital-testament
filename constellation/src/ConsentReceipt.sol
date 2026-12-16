// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {ERC721} from "openzeppelin-contracts/token/ERC721/ERC721.sol";
import {Strings} from "openzeppelin-contracts/utils/Strings.sol";
import {Base64} from "openzeppelin-contracts/utils/Base64.sol";

interface IReceiptSource {
    /// @return formHash       which consent form text was signed
    /// @return consentCommit  salted commitment to the signed record
    /// @return signedAt       when
    /// @return consentEnds    when the consent term runs out
    /// @return status         0 in force, 1 paused, 2 withdrawn, 3 expired
    function receiptCard(uint256 personaId) external view returns (bytes32, bytes32, uint64, uint64, uint8);
}

/// @title ConsentReceipt
/// @notice Proof that a real person consented to be simulated, held by that
///         person, and by nobody else, ever.
///
///         The receipt is SOULBOUND (ERC-5192). The consent form this
///         system runs on says a Digital Self is never sold, licensed, or
///         pledged as property, and that the agreement cannot be
///         transferred. So the token that stands for it cannot move. There
///         is no approval, no marketplace, and no bankruptcy estate that
///         can reach it.
///
///         It carries NO PERSONAL INFORMATION. A blockchain cannot forget,
///         so the only things written here are the hash of the public form
///         text and a salted commitment to the signed record. Delete the
///         record and its salt off-chain and the commitment is noise.
contract ConsentReceipt is ERC721 {
    using Strings for uint256;

    address public cast;
    address private _deployer;

    /// @dev ERC-5192
    event Locked(uint256 tokenId);

    error NotCast();
    error AlreadyBound();
    error Soulbound();

    constructor() ERC721("Testament Consent Receipt", "CONSENT") {
        _deployer = msg.sender;
    }

    /// @notice One-time wiring to the license contract, after which the
    ///         deployer has no power here at all.
    function bind(address _cast) external {
        if (msg.sender != _deployer || cast != address(0)) revert AlreadyBound();
        cast = _cast;
        _deployer = address(0);
    }

    function mint(address to, uint256 personaId) external {
        if (msg.sender != cast) revert NotCast();
        _mint(to, personaId);
        emit Locked(personaId);
    }

    /// @notice ERC-5192: every receipt is locked, always.
    function locked(uint256 id) external view returns (bool) {
        _requireOwned(id);
        return true;
    }

    function supportsInterface(bytes4 interfaceId) public view override returns (bool) {
        return interfaceId == 0xb45a3c0e // ERC-5192
            || super.supportsInterface(interfaceId);
    }

    function _update(address to, uint256 id, address auth) internal override returns (address from) {
        from = super._update(to, id, auth);
        if (from != address(0)) revert Soulbound();
    }

    /// @notice The certificate, drawn on-chain: no server, no IPFS.
    function tokenURI(uint256 id) public view override returns (string memory) {
        _requireOwned(id);
        (bytes32 form, bytes32 commit,, uint64 ends, uint8 status) = IReceiptSource(cast).receiptCard(id);
        string memory state = _state(status);
        bytes memory image = _svg(id, form, commit, state, status == 0);
        bytes memory json = abi.encodePacked(
            '{"name":"Consent Receipt #',
            id.toString(),
            '","description":"Proof that a real person consented to be simulated as a character. ',
            "Soulbound: it cannot be sold, transferred, or pledged. It carries no personal information.",
            '","attributes":[{"trait_type":"Consent","value":"',
            state,
            '"},{"display_type":"date","trait_type":"Term ends","value":',
            uint256(ends).toString()
        );
        json = abi.encodePacked(json, '}],"image":"data:image/svg+xml;base64,', Base64.encode(image), '"}');
        return string(abi.encodePacked("data:application/json;base64,", Base64.encode(json)));
    }

    function _state(uint8 s) internal pure returns (string memory) {
        if (s == 0) return "in force";
        if (s == 1) return "paused";
        if (s == 2) return "withdrawn";
        return "expired";
    }

    function _svg(uint256 id, bytes32 form, bytes32 commit, string memory state, bool good)
        internal
        pure
        returns (bytes memory)
    {
        bytes memory head = abi.encodePacked(
            '<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 480 300" font-family="monospace">',
            '<rect width="480" height="300" fill="#0b0e14"/>',
            '<rect x="10" y="10" width="460" height="280" rx="10" fill="none" stroke="#d4a94e"/>',
            '<text x="30" y="46" fill="#d4a94e" font-size="12" letter-spacing="4">CONSENT RECEIPT</text>',
            '<text x="30" y="96" fill="#e9edf3" font-size="30" font-family="Georgia,serif">Persona #',
            id.toString(),
            '</text><text x="30" y="120" fill="#8b96a5" font-size="11">a real person signed this / soulbound / no personal data</text>'
        );
        bytes memory foot = abi.encodePacked(
            '<circle cx="36" cy="258" r="5" fill="',
            good ? "#7fc8a0" : "#e08a7a",
            '"/><text x="50" y="262" fill="#e9edf3" font-size="12">consent ',
            state,
            "</text></svg>"
        );
        return abi.encodePacked(head, _row(160, "FORM", form), _row(204, "CONSENT COMMITMENT", commit), foot);
    }

    function _row(uint256 y, string memory label, bytes32 h) internal pure returns (bytes memory) {
        return abi.encodePacked(
            '<text x="30" y="',
            y.toString(),
            '" fill="#8b96a5" font-size="9" letter-spacing="2">',
            label,
            '</text><text x="30" y="',
            (y + 16).toString(),
            '" fill="#f0d48a" font-size="9.5">',
            Strings.toHexString(uint256(h), 32),
            "</text>"
        );
    }
}
