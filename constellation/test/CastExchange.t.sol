// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {NPCLicense} from "../src/NPCLicense.sol";
import {CastExchange, INotes} from "../src/CastExchange.sol";
import {ConsentReceipt} from "../src/ConsentReceipt.sol";
import {CastFixture} from "./NPCLicense.t.sol";

contract CastExchangeTest is CastFixture {
    CastExchange ex;
    uint256 pid;
    uint256 note;

    function setUp() public {
        _deploy();
        ex = new CastExchange(INotes(address(cast)));
        cast.setChannel(address(ex), true);
        pid = _register(person);
        vm.deal(studio, 10 ether);
        vm.deal(world, 10 ether);
        note = _one(pid, 90);
    }

    function _list(uint256 price) internal {
        vm.startPrank(studio);
        cast.approve(address(ex), note);
        ex.list(note, price);
        vm.stopPrank();
    }

    function test_resale_binds_the_buyer_and_pays_the_person() public {
        _list(0.05 ether);
        vm.prank(world);
        vm.expectRevert(CastExchange.WrongTerms.selector);
        ex.buy{value: 0.05 ether}(note, keccak256("did not read them"));

        vm.prank(world);
        ex.buy{value: 0.05 ether}(note, TERMS);
        assertEq(cast.licensee(note), world); // the license moved
        assertEq(cast.owed(person), 0.0025 ether); // 5%, no platform cut
        assertEq(ex.owed(studio), 0.0475 ether);
        assertEq(address(ex).balance, 0.0475 ether);

        vm.prank(studio);
        ex.claim();
        assertEq(address(ex).balance, 0);
    }

    function test_refund_right_travels_with_the_note() public {
        _list(0.05 ether);
        vm.prank(world);
        ex.buy{value: 0.05 ether}(note, TERMS);
        vm.prank(person);
        cast.withdrawConsent(pid);
        vm.warp(block.timestamp + 30 days);
        cast.refund(note);
        assertEq(cast.owed(world), uint256(PRICE) * 60); // new holder, unused days
        assertEq(cast.owed(studio), 0);
    }

    function test_nothing_is_resold_after_the_person_withdraws() public {
        _list(0.05 ether);
        vm.prank(person);
        cast.withdrawConsent(pid);
        assertTrue(cast.isValid(note)); // still running, for 30 more days
        vm.prank(world);
        vm.expectRevert(NPCLicense.Closed.selector);
        ex.buy{value: 0.05 ether}(note, TERMS);
        assertEq(cast.ownerOf(note), studio);
    }

    function test_cannot_sell_time_that_has_run_out() public {
        _list(0.05 ether);
        vm.warp(block.timestamp + 90 days);
        vm.prank(world);
        vm.expectRevert(CastExchange.Spent.selector);
        ex.buy{value: 0.05 ether}(note, TERMS);
        vm.prank(studio);
        vm.expectRevert(CastExchange.Spent.selector);
        ex.list(note, 1);
    }

    function test_only_owner_lists_and_price_is_exact() public {
        vm.prank(world);
        vm.expectRevert(CastExchange.NotOwner.selector);
        ex.list(note, 1 ether);
        vm.prank(studio);
        vm.expectRevert(CastExchange.ZeroPrice.selector);
        ex.list(note, 0);
        _list(0.05 ether);
        vm.startPrank(world);
        vm.expectRevert(CastExchange.WrongPayment.selector);
        ex.buy{value: 0.04 ether}(note, TERMS);
        vm.expectRevert(CastExchange.NotListed.selector);
        ex.buy{value: 1}(999, TERMS);
        vm.stopPrank();
    }

    function test_cancel() public {
        _list(0.05 ether);
        vm.prank(world);
        vm.expectRevert(CastExchange.NotOwner.selector);
        ex.cancel(note);
        vm.prank(studio);
        ex.cancel(note);
        vm.prank(world);
        vm.expectRevert(CastExchange.NotListed.selector);
        ex.buy{value: 0.05 ether}(note, TERMS);
    }

    function test_the_consent_receipt_has_no_market() public {
        // the exchange only knows notes; the receipt cannot move at all
        ConsentReceipt r = cast.receipt();
        vm.prank(person);
        vm.expectRevert(ConsentReceipt.Soulbound.selector);
        r.transferFrom(person, address(ex), pid);
    }

    function testFuzz_exchange_holds_exactly_what_it_owes(uint96 price) public {
        price = uint96(bound(price, 1, 5 ether));
        _list(price);
        vm.prank(world);
        ex.buy{value: price}(note, TERMS);
        assertEq(ex.owed(studio), address(ex).balance);
    }
}
