// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Test} from "forge-std/Test.sol";
import {NPCLicense} from "../src/NPCLicense.sol";

contract Refuser {
    // no receive(): any ETH push to this address reverts
}

contract NPCLicenseTest is Test {
    NPCLicense cast;
    address person = makeAddr("person");
    address agent = makeAddr("agent");
    address studio = makeAddr("studio");
    address world = makeAddr("world");
    uint96 constant PRICE = 0.001 ether; // per day
    bytes32 constant TERMS = keccak256("customer-license-v0.1");

    receive() external payable {}

    function setUp() public {
        cast = new NPCLicense(500, TERMS); // 5% fee
        vm.deal(studio, 100 ether);
    }

    function _register(address payee, bool isAgent)
        internal
        returns (uint256)
    {
        return cast.registerPersona(
            person,
            payee,
            isAgent,
            NPCLicense.Source.Inferred,
            PRICE,
            365,
            keccak256("soul"),
            keccak256("consent"),
            "@person"
        );
    }

    function test_register_onlySteward() public {
        vm.prank(studio);
        vm.expectRevert(NPCLicense.NotSteward.selector);
        cast.registerPersona(
            person,
            person,
            false,
            NPCLicense.Source.Inferred,
            PRICE,
            365,
            bytes32(0),
            bytes32(0),
            "x"
        );
    }

    function test_bulk_issue_pays_person_and_agent() public {
        uint256 a = _register(person, false);
        uint256 b = _register(agent, true);
        uint256[] memory ids = new uint256[](3);
        uint32[] memory terms = new uint32[](3);
        (ids[0], ids[1], ids[2]) = (a, b, b);
        (terms[0], terms[1], terms[2]) = (30, 90, 10);
        uint256 total = uint256(PRICE) * 130;

        vm.prank(studio);
        uint256 first = cast.issue{value: total}(studio, ids, terms);

        assertEq(cast.balanceOf(studio), 3);
        assertEq(cast.ownerOf(first + 2), studio);
        assertEq(cast.owed(person), uint256(PRICE) * 30 * 95 / 100);
        assertEq(cast.owed(agent), uint256(PRICE) * 100 * 95 / 100);
        assertEq(cast.owed(address(this)), total * 5 / 100);
        (,, uint64 exp,, bytes32 th) = cast.licenses(first);
        assertEq(exp, block.timestamp + 30 days);
        assertEq(th, TERMS);

        vm.prank(agent);
        cast.withdraw();
        assertEq(agent.balance, uint256(PRICE) * 100 * 95 / 100);
        vm.prank(agent);
        vm.expectRevert(NPCLicense.NothingOwed.selector);
        cast.withdraw();
    }

    function test_issue_wrong_payment_reverts() public {
        uint256 a = _register(person, false);
        uint256[] memory ids = new uint256[](1);
        uint32[] memory terms = new uint32[](1);
        ids[0] = a;
        terms[0] = 30;
        vm.startPrank(studio);
        vm.expectRevert(NPCLicense.WrongPayment.selector);
        cast.issue{value: uint256(PRICE) * 30 - 1}(studio, ids, terms);
        vm.expectRevert(NPCLicense.WrongPayment.selector);
        cast.issue{value: uint256(PRICE) * 30 + 1}(studio, ids, terms);
        terms[0] = 366;
        vm.expectRevert(NPCLicense.BadTerm.selector);
        cast.issue{value: uint256(PRICE) * 366}(studio, ids, terms);
    }

    function _one(uint256 pid, uint32 d) internal returns (uint256) {
        uint256[] memory ids = new uint256[](1);
        uint32[] memory terms = new uint32[](1);
        ids[0] = pid;
        terms[0] = d;
        vm.prank(studio);
        return cast.issue{value: uint256(PRICE) * d}(studio, ids, terms);
    }

    function test_bearer_and_expiry() public {
        uint256 id = _one(_register(person, false), 30);
        assertEq(cast.licensee(id), studio);

        // the note is a bearer instrument: the license follows the token
        vm.prank(studio);
        cast.transferFrom(studio, world, id);
        assertEq(cast.licensee(id), world);

        vm.warp(block.timestamp + 30 days);
        assertFalse(cast.isValid(id));
        assertEq(cast.licensee(id), address(0));
        assertEq(cast.ownerOf(id), world); // the spent note still exists
    }

    function test_consent_withdrawal_is_prospective() public {
        uint256 pid = _register(person, false);
        uint256 id = _one(pid, 30);

        vm.prank(studio);
        vm.expectRevert(NPCLicense.NotController.selector);
        cast.setActive(pid, false);

        vm.prank(person);
        cast.setActive(pid, false);

        assertTrue(cast.isValid(id)); // outstanding note runs off

        uint256[] memory ids = new uint256[](1);
        uint32[] memory terms = new uint32[](1);
        ids[0] = pid;
        terms[0] = 30;
        vm.startPrank(studio);
        vm.expectRevert(NPCLicense.Inactive.selector);
        cast.issue{value: uint256(PRICE) * 30}(studio, ids, terms);
        vm.expectRevert(NPCLicense.Inactive.selector);
        cast.renew{value: uint256(PRICE) * 30}(id, 30);
        vm.stopPrank();
    }

    function test_renew_extends_from_expiry_or_now() public {
        uint256 id = _one(_register(person, false), 30);
        uint256 t0 = block.timestamp;
        vm.prank(studio);
        cast.renew{value: uint256(PRICE) * 10}(id, 10);
        (,, uint64 exp,,) = cast.licenses(id);
        assertEq(exp, t0 + 40 days);

        vm.warp(t0 + 100 days); // lapsed: renewal restarts from now
        vm.prank(studio);
        cast.renew{value: uint256(PRICE) * 5}(id, 5);
        (,, exp,,) = cast.licenses(id);
        assertEq(exp, t0 + 105 days);
        assertTrue(cast.isValid(id));
    }

    function test_revoke_for_cause() public {
        uint256 id = _one(_register(person, false), 30);
        vm.prank(person);
        vm.expectRevert(NPCLicense.NotSteward.selector);
        cast.revoke(id, bytes32(0));

        cast.revoke(id, keccak256("notice"));
        assertFalse(cast.isValid(id));
        vm.prank(studio);
        vm.expectRevert(NPCLicense.Revoked.selector);
        cast.renew{value: uint256(PRICE)}(id, 1);
    }

    function test_controller_reroutes_payee_and_hands_off() public {
        uint256 pid = _register(person, false);
        vm.prank(person);
        cast.setPayee(pid, agent, true);
        _one(pid, 10);
        assertEq(cast.owed(agent), uint256(PRICE) * 10 * 95 / 100);
        assertEq(cast.owed(person), 0);

        address executor = makeAddr("executor");
        vm.prank(person);
        cast.setController(pid, executor);
        vm.prank(person);
        vm.expectRevert(NPCLicense.NotController.selector);
        cast.setActive(pid, false);
        vm.prank(executor);
        cast.setActive(pid, false);
    }

    function test_steward_can_suspend_but_not_reactivate() public {
        uint256 pid = _register(person, false);
        cast.suspendPersona(pid);
        (,,, bool active,,,,,,) = cast.personas(pid);
        assertFalse(active);
        vm.expectRevert(NPCLicense.NotController.selector);
        cast.setActive(pid, true);
    }

    function test_refusing_payee_cannot_block_bulk_sale() public {
        address refuser = address(new Refuser());
        uint256 a = _register(refuser, false);
        uint256 b = _register(person, false);
        uint256[] memory ids = new uint256[](2);
        uint32[] memory terms = new uint32[](2);
        (ids[0], ids[1]) = (a, b);
        (terms[0], terms[1]) = (1, 1);
        vm.prank(studio);
        cast.issue{value: uint256(PRICE) * 2}(studio, ids, terms);
        assertEq(cast.balanceOf(studio), 2);
    }

    function test_fee_cap_and_tokenURI() public {
        vm.expectRevert(NPCLicense.FeeTooHigh.selector);
        cast.setFee(2001);
        uint256 id = _one(_register(person, false), 30);
        string memory uri = cast.tokenURI(id);
        assertEq(bytes(uri).length > 40, true);
    }

    function testFuzz_accounting_conserves_value(uint32 d1, uint32 d2)
        public
    {
        d1 = uint32(bound(d1, 1, 365));
        d2 = uint32(bound(d2, 1, 365));
        uint256 a = _register(person, false);
        uint256 b = _register(agent, true);
        _one(a, d1);
        _one(b, d2);
        assertEq(
            cast.owed(person) + cast.owed(agent) + cast.owed(address(this)),
            address(cast).balance
        );
    }
}
