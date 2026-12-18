// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {NPCLicense} from "../src/NPCLicense.sol";
import {ConsentReceipt} from "../src/ConsentReceipt.sol";

contract Refuser {
    // no receive(): any ETH push to this address reverts
}

abstract contract CastFixture is Test {
    NPCLicense cast;
    address person = makeAddr("person");
    address agent = makeAddr("agent");
    address child = makeAddr("child");
    address charity = makeAddr("charity");
    address studio = makeAddr("studio");
    address world = makeAddr("world");
    uint96 constant PRICE = 0.001 ether; // per day
    bytes32 constant TERMS = keccak256("customer-terms");

    receive() external payable {}

    function _deploy() internal {
        ConsentReceipt r = new ConsentReceipt();
        cast = new NPCLicense(500, TERMS, r); // 5% fee
        r.bind(address(cast));
    }

    function _reg(address who, address[] memory payees, uint16[] memory bps) internal returns (uint256) {
        return cast.registerPersona(
            NPCLicense.Registration({
                participant: who,
                source: NPCLicense.Source.Inferred,
                pricePerDayWei: PRICE,
                maxTermDays: 365,
                consentDays: 730,
                formHash: keccak256("form"),
                consentCommit: keccak256("salt|record"),
                characterCommit: keccak256("salt|character"),
                payees: payees,
                bps: bps
            })
        );
    }

    function _register(address payee) internal returns (uint256) {
        address[] memory to = new address[](1);
        uint16[] memory bps = new uint16[](1);
        to[0] = payee;
        bps[0] = 10_000;
        return _reg(person, to, bps);
    }

    function _one(uint256 pid, uint32 d) internal returns (uint256) {
        uint256[] memory ids = new uint256[](1);
        uint32[] memory terms = new uint32[](1);
        ids[0] = pid;
        terms[0] = d;
        vm.prank(studio);
        return cast.issue{value: uint256(PRICE) * d}(studio, ids, terms);
    }
}

contract NPCLicenseTest is CastFixture {
    function setUp() public {
        _deploy();
        vm.deal(studio, 100 ether);
    }

    // ---------------------------------------------------- consent receipt

    function test_receipt_is_soulbound_and_carries_no_name() public {
        uint256 pid = _register(person);
        ConsentReceipt r = cast.receipt();
        assertEq(r.ownerOf(pid), person);
        assertTrue(r.locked(pid));
        assertTrue(r.supportsInterface(0xb45a3c0e)); // ERC-5192

        vm.prank(person);
        vm.expectRevert(ConsentReceipt.Soulbound.selector);
        r.transferFrom(person, studio, pid);

        vm.prank(person);
        r.approve(studio, pid); // approval is harmless: the move still fails
        vm.prank(studio);
        vm.expectRevert(ConsentReceipt.Soulbound.selector);
        r.transferFrom(person, studio, pid);

        vm.expectRevert(ConsentReceipt.NotCast.selector);
        r.mint(studio, 99);
        vm.expectRevert(ConsentReceipt.AlreadyBound.selector);
        r.bind(studio); // wired once, then nobody
        assertGt(bytes(r.tokenURI(pid)).length, 1500); // on-chain certificate
    }

    function test_register_onlySteward_and_bounds() public {
        address[] memory to = new address[](1);
        uint16[] memory bps = new uint16[](1);
        to[0] = person;
        bps[0] = 10_000;
        vm.prank(studio);
        vm.expectRevert(NPCLicense.NotSteward.selector);
        _reg(person, to, bps);
        bps[0] = 9_999;
        vm.expectRevert(NPCLicense.BadPayees.selector);
        _reg(person, to, bps);
    }

    // ------------------------------------------------- paid by the day

    function test_fee_is_earned_daily_not_up_front() public {
        uint256 id = _one(_register(person), 30);
        assertEq(cast.earned(id), 0);
        cast.settle(id);
        assertEq(cast.owed(person), 0);

        vm.warp(block.timestamp + 10 days);
        cast.settle(id);
        uint256 third = uint256(PRICE) * 10;
        assertEq(cast.owed(person), third * 95 / 100);
        assertEq(cast.owed(address(this)), third * 5 / 100);

        vm.warp(block.timestamp + 100 days);
        cast.settle(id);
        cast.settle(id); // idempotent
        assertEq(cast.owed(person) + cast.owed(address(this)), uint256(PRICE) * 30);

        vm.prank(person);
        cast.claim();
        assertEq(person.balance, uint256(PRICE) * 30 * 95 / 100);
    }

    function test_share_splits_across_family_and_charity() public {
        address[] memory to = new address[](3);
        uint16[] memory bps = new uint16[](3);
        (to[0], to[1], to[2]) = (agent, child, charity);
        (bps[0], bps[1], bps[2]) = (5000, 3000, 2000);
        uint256 id = _one(_reg(person, to, bps), 100);
        vm.warp(block.timestamp + 100 days);
        cast.settle(id);
        uint256 net = uint256(PRICE) * 100 * 95 / 100;
        assertEq(cast.owed(agent), net * 50 / 100);
        assertEq(cast.owed(child), net * 30 / 100);
        assertEq(cast.owed(charity), net - net * 50 / 100 - net * 30 / 100);

        // the person re-routes; a stranger cannot
        address[] memory one = new address[](1);
        uint16[] memory all = new uint16[](1);
        one[0] = child;
        all[0] = 10_000;
        vm.prank(studio);
        vm.expectRevert(NPCLicense.NotParticipant.selector);
        cast.setPayees(1, one, all);
        vm.prank(person);
        cast.setPayees(1, one, all);
        assertEq(cast.payeesOf(1).length, 1);
    }

    function test_person_always_gets_at_least_half() public {
        vm.expectRevert(NPCLicense.FeeTooHigh.selector);
        cast.setFee(5001);
        cast.setFee(5000);
    }

    function test_fee_is_fixed_when_the_person_signs() public {
        uint256 id = _one(_register(person), 10);
        cast.setFee(5000); // later hike does not reach this persona
        vm.warp(block.timestamp + 10 days);
        cast.settle(id);
        assertEq(cast.owed(person), uint256(PRICE) * 10 * 95 / 100);
    }

    // --------------------------------------------------- changing your mind

    function test_withdrawal_ends_everything_in_thirty_days_with_refunds() public {
        uint256 pid = _register(person);
        uint256 id = _one(pid, 300);
        uint256 t0 = block.timestamp;
        vm.warp(t0 + 100 days);

        vm.prank(studio);
        vm.expectRevert(NPCLicense.NotAllowed.selector);
        cast.withdrawConsent(pid);
        vm.prank(person);
        cast.withdrawConsent(pid);

        // sales stop at once
        assertFalse(cast.isOpen(pid));
        uint256[] memory ids = new uint256[](1);
        uint32[] memory terms = new uint32[](1);
        (ids[0], terms[0]) = (pid, 1);
        vm.prank(studio);
        vm.expectRevert(NPCLicense.Closed.selector);
        cast.issue{value: PRICE}(studio, ids, terms);

        // the running note winds down
        assertTrue(cast.isValid(id));
        assertEq(cast.endOf(id), t0 + 130 days);
        vm.expectRevert(NPCLicense.NothingToRefund.selector);
        cast.refund(id); // not until it has actually ended
        vm.warp(t0 + 130 days);
        assertFalse(cast.isValid(id));
        assertEq(cast.licensee(id), address(0));

        // the holder gets the unused 170 days back; the person keeps 130
        cast.refund(id);
        assertEq(cast.owed(studio), uint256(PRICE) * 170);
        vm.expectRevert(NPCLicense.NothingToRefund.selector);
        cast.refund(id);
        vm.warp(t0 + 400 days);
        cast.settle(id);
        assertEq(cast.owed(person) + cast.owed(address(this)), uint256(PRICE) * 130);
        assertEq(address(cast).balance, uint256(PRICE) * 300);

        vm.prank(person);
        vm.expectRevert(NPCLicense.Closed.selector);
        cast.withdrawConsent(pid);
        vm.prank(person);
        vm.expectRevert(NPCLicense.Closed.selector);
        cast.renewConsent(pid, 365, bytes32(0));
    }

    function test_emergency_stop_is_immediate() public {
        uint256 pid = _register(person);
        uint256 id = _one(pid, 100);
        vm.warp(block.timestamp + 25 days);
        vm.prank(person);
        vm.expectRevert(NPCLicense.NotSteward.selector);
        cast.emergencyStop(pid, bytes32(0));
        cast.emergencyStop(pid, keccak256("report"));
        assertFalse(cast.isValid(id));
        cast.refund(id);
        assertEq(cast.owed(studio), uint256(PRICE) * 75);
    }

    function test_consent_expires_and_only_the_person_renews() public {
        uint256 pid = _register(person); // 730-day term
        vm.warp(block.timestamp + 400 days);
        uint256[] memory ids = new uint256[](1);
        uint32[] memory terms = new uint32[](1);
        (ids[0], terms[0]) = (pid, 365);
        vm.startPrank(studio);
        vm.expectRevert(NPCLicense.PastConsent.selector); // would outlast the term
        cast.issue{value: uint256(PRICE) * 365}(studio, ids, terms);
        terms[0] = 330;
        cast.issue{value: uint256(PRICE) * 330}(studio, ids, terms);
        vm.stopPrank();

        vm.warp(block.timestamp + 330 days); // term over: silence is not renewal
        assertFalse(cast.isOpen(pid));
        vm.expectRevert(NPCLicense.NotParticipant.selector);
        cast.renewConsent(pid, 365, keccak256("new"));
        vm.prank(person);
        vm.expectRevert(NPCLicense.BadTerm.selector);
        cast.renewConsent(pid, 731, keccak256("new"));
        vm.prank(person);
        cast.renewConsent(pid, 365, keccak256("new"));
        assertTrue(cast.isOpen(pid));
    }

    function test_representative_can_only_narrow() public {
        uint256 pid = _register(person);
        address rep = makeAddr("rep");
        vm.prank(rep);
        vm.expectRevert(NPCLicense.NotAllowed.selector);
        cast.pause(pid, true);
        vm.prank(person);
        cast.setRepresentative(pid, rep);

        vm.prank(rep);
        cast.pause(pid, true);
        assertFalse(cast.isOpen(pid));
        vm.prank(rep);
        vm.expectRevert(NPCLicense.NotAllowed.selector);
        cast.pause(pid, false); // cannot resume
        vm.prank(rep);
        vm.expectRevert(NPCLicense.NotParticipant.selector);
        cast.setTerms(pid, 1, 1); // cannot re-price
        vm.prank(person);
        cast.pause(pid, false);
        assertTrue(cast.isOpen(pid));
        vm.prank(rep);
        cast.withdrawConsent(pid); // can end it
        assertFalse(cast.isOpen(pid));
    }

    function test_steward_can_suspend_but_holds_none_of_the_persons_rights() public {
        uint256 pid = _register(person);
        cast.suspend(pid, true);
        assertFalse(cast.isOpen(pid));
        vm.prank(person);
        cast.pause(pid, false); // the person cannot lift a suspension
        assertFalse(cast.isOpen(pid));
        vm.expectRevert(NPCLicense.NotAllowed.selector);
        cast.withdrawConsent(pid);
        vm.expectRevert(NPCLicense.NotParticipant.selector);
        cast.setTerms(pid, 1, 1);
        cast.suspend(pid, false);
        assertTrue(cast.isOpen(pid));
    }

    // ---------------------------------------------------------------- notes

    function test_bulk_issue_exact_payment_and_terms() public {
        uint256 a = _register(person);
        uint256 b = _register(agent);
        uint256[] memory ids = new uint256[](3);
        uint32[] memory terms = new uint32[](3);
        (ids[0], ids[1], ids[2]) = (a, b, b);
        (terms[0], terms[1], terms[2]) = (30, 90, 10);
        uint256 total = uint256(PRICE) * 130;
        vm.startPrank(studio);
        vm.expectRevert(NPCLicense.WrongPayment.selector);
        cast.issue{value: total - 1}(studio, ids, terms);
        uint256 first = cast.issue{value: total}(studio, ids, terms);
        vm.stopPrank();
        assertEq(cast.balanceOf(studio), 3);
        assertEq(cast.licensee(first + 2), studio);
        assertEq(cast.termsOf(first), TERMS);
        terms[0] = 366;
        vm.prank(studio);
        vm.expectRevert(NPCLicense.BadTerm.selector);
        cast.issue{value: uint256(PRICE) * 466}(studio, ids, terms);
    }

    function test_notes_expire_and_do_not_move_outside_a_channel() public {
        uint256 id = _one(_register(person), 30);
        vm.prank(studio);
        vm.expectRevert(NPCLicense.NotAChannel.selector);
        cast.transferFrom(studio, world, id);

        cast.setChannel(studio, true); // e.g. a registered exchange
        vm.prank(studio);
        cast.transferFrom(studio, world, id);
        assertEq(cast.licensee(id), world);

        vm.warp(block.timestamp + 30 days);
        assertFalse(cast.isValid(id));
        assertEq(cast.ownerOf(id), world); // the spent note still exists
        assertEq(cast.refundable(id), 0); // ran its full term
    }

    function test_revoke_for_breach_forfeits_to_the_person() public {
        uint256 id = _one(_register(person), 30);
        vm.prank(person);
        vm.expectRevert(NPCLicense.NotSteward.selector);
        cast.revoke(id, bytes32(0));
        cast.revoke(id, keccak256("notice"));
        assertFalse(cast.isValid(id));
        assertEq(cast.refundable(id), 0);
        vm.warp(block.timestamp + 30 days);
        cast.settle(id);
        assertEq(cast.owed(person), uint256(PRICE) * 30 * 95 / 100);
    }

    function test_refusing_payee_cannot_block_anyone() public {
        address[] memory to = new address[](2);
        uint16[] memory bps = new uint16[](2);
        (to[0], to[1]) = (address(new Refuser()), child);
        (bps[0], bps[1]) = (5000, 5000);
        uint256 id = _one(_reg(person, to, bps), 10);
        vm.warp(block.timestamp + 10 days);
        cast.settle(id);
        vm.prank(child);
        cast.claim();
        assertGt(child.balance, 0);
    }

    function test_nothing_personal_in_note_metadata() public {
        uint256 id = _one(_register(person), 30);
        assertGt(bytes(cast.tokenURI(id)).length, 40);
    }

    function testFuzz_escrow_always_covers_what_is_owed(uint32 d1, uint32 d2, uint32 wait, bool withdraw) public {
        d1 = uint32(bound(d1, 1, 365));
        d2 = uint32(bound(d2, 1, 365));
        wait = uint32(bound(wait, 0, 500 days));
        uint256 pid = _register(person);
        uint256 a = _one(pid, d1);
        uint256 b = _one(pid, d2);
        vm.warp(block.timestamp + wait / 2);
        if (withdraw) {
            vm.prank(person);
            cast.withdrawConsent(pid);
        }
        vm.warp(block.timestamp + wait);
        cast.settle(a);
        cast.settle(b);
        if (cast.refundable(a) > 0 && block.timestamp >= cast.endOf(a)) cast.refund(a);
        if (cast.refundable(b) > 0 && block.timestamp >= cast.endOf(b)) cast.refund(b);
        uint256 credited = cast.owed(person) + cast.owed(address(this)) + cast.owed(studio);
        assertLe(credited, address(cast).balance);
        // once everything has ended, every wei is accounted for
        vm.warp(block.timestamp + 400 days);
        cast.settle(a);
        cast.settle(b);
        if (cast.refundable(a) > 0) cast.refund(a);
        if (cast.refundable(b) > 0) cast.refund(b);
        assertEq(cast.owed(person) + cast.owed(address(this)) + cast.owed(studio), address(cast).balance);
    }
}
