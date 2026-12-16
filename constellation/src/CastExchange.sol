// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

interface INotes {
    function ownerOf(uint256 id) external view returns (address);
    function isValid(uint256 id) external view returns (bool);
    function transferFrom(address from, address to, uint256 id) external;
    function payRoyalty(uint256 id) external payable;
    function RESALE_BPS() external view returns (uint16);
    function termsOf(uint256 id) external view returns (bytes32);
}

/// @title CastExchange
/// @notice The resale channel for notes. The consent form allows access to
///         be sold on only "through channels that bind the new holder to
///         these same rules and keep paying your share" (Part 6, item 6).
///         This is that channel, and NPCLicense will not move a note any
///         other way.
///
///           - Binds the new holder: `buy` takes the hash of the customer
///             terms the note was issued under. A buyer who has not read
///             them cannot supply it; the acceptance is logged on-chain.
///           - Keeps paying the person: a fixed share of every resale goes
///             to the persona's payees before the seller is paid.
///           - Sells only live time: an ended or revoked note has nothing
///             in it and cannot be listed or bought.
///
///         What is traded here is time-limited access. The consent itself
///         (ConsentReceipt) is soulbound and has no market.
///
///         Non-custodial: the seller keeps the note until the sale and only
///         approves this contract. Fixed-price asks, no exchange fee.
contract CastExchange {
    struct Ask {
        address seller;
        uint256 price;
    }

    INotes public immutable notes;

    mapping(uint256 id => Ask) public asks;
    mapping(address => uint256) public owed;

    event Listed(uint256 indexed id, address indexed seller, uint256 price);
    event Cancelled(uint256 indexed id);
    event Sold(uint256 indexed id, address indexed buyer, address seller, uint256 price, uint256 royalty);
    event TermsAccepted(uint256 indexed id, address indexed holder, bytes32 termsHash);
    event Claimed(address indexed who, uint256 amount);

    error NotOwner();
    error NotListed();
    error Stale();
    error Spent();
    error WrongPayment();
    error WrongTerms();
    error ZeroPrice();
    error NothingOwed();

    constructor(INotes _notes) {
        notes = _notes;
    }

    /// @notice Offer a live note at a fixed price. Approve this contract first.
    function list(uint256 id, uint256 price) external {
        if (price == 0) revert ZeroPrice();
        if (notes.ownerOf(id) != msg.sender) revert NotOwner();
        if (!notes.isValid(id)) revert Spent();
        asks[id] = Ask(msg.sender, price);
        emit Listed(id, msg.sender, price);
    }

    /// @notice Withdraw an ask. Anyone may clear an ask whose seller no
    ///         longer owns the note.
    function cancel(uint256 id) external {
        Ask memory a = asks[id];
        if (a.seller == address(0)) revert NotListed();
        if (msg.sender != a.seller && notes.ownerOf(id) == a.seller) {
            revert NotOwner();
        }
        delete asks[id];
        emit Cancelled(id);
    }

    /// @notice Buy a note and accept its terms in the same act.
    /// @param termsHash the hash of the customer terms recorded in the note
    function buy(uint256 id, bytes32 termsHash) external payable {
        Ask memory a = asks[id];
        if (a.seller == address(0)) revert NotListed();
        if (msg.value != a.price) revert WrongPayment();
        if (notes.ownerOf(id) != a.seller) revert Stale();
        if (!notes.isValid(id)) revert Spent();
        if (termsHash != notes.termsOf(id)) revert WrongTerms();
        delete asks[id];

        uint256 royalty = a.price * notes.RESALE_BPS() / 10_000;
        owed[a.seller] += a.price - royalty;
        emit TermsAccepted(id, msg.sender, termsHash);
        emit Sold(id, msg.sender, a.seller, a.price, royalty);
        notes.transferFrom(a.seller, msg.sender, id);
        if (royalty != 0) notes.payRoyalty{value: royalty}(id);
    }

    function claim() external {
        uint256 amount = owed[msg.sender];
        if (amount == 0) revert NothingOwed();
        owed[msg.sender] = 0;
        (bool ok,) = msg.sender.call{value: amount}("");
        require(ok, "claim failed");
        emit Claimed(msg.sender, amount);
    }
}
