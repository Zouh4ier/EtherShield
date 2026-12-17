// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {VulnerableAuction} from "../src/vulnerable/VulnerableAuction.sol";
import {FixedAuction} from "../src/fixed/FixedAuction.sol";
import {DoSAttacker} from "../src/attackers/DoSAttacker.sol";

contract DoSTest is Test {
    VulnerableAuction vulnA;
    FixedAuction fixedA;

    address alice = makeAddr("alice");
    address bob = makeAddr("bob");
    address hacker = makeAddr("hacker");

    function setUp() public {
        vulnA = new VulnerableAuction();
        fixedA = new FixedAuction();

        vm.deal(alice, 10 ether);
        vm.deal(bob, 10 ether);
        vm.deal(hacker, 10 ether);
    }

    // BEFORE FIX: the attacker becomes leader and nobody can outbid him
    function test_exploit_attacker_blocks_auction() public {
        vm.prank(alice);
        vulnA.bid{value: 1 ether}();

        vm.startPrank(hacker);
        DoSAttacker attacker = new DoSAttacker(address(vulnA));
        attacker.attack{value: 2 ether}();
        vm.stopPrank();

        // Bob offers much more, but the refund to the attacker fails
        vm.prank(bob);
        vm.expectRevert(bytes("refund failed"));
        vulnA.bid{value: 5 ether}();

        assertEq(vulnA.highestBidder(), address(attacker), "attacker stays leader forever");
        assertEq(vulnA.highestBid(), 2 ether, "auction is frozen at 2 ether");
    }

    // AFTER FIX: the same attack does not block anybody
    function test_fixed_auction_keeps_working() public {
        vm.prank(alice);
        fixedA.bid{value: 1 ether}();

        vm.startPrank(hacker);
        DoSAttacker attacker = new DoSAttacker(address(fixedA));
        attacker.attack{value: 2 ether}();
        vm.stopPrank();

        vm.prank(bob);
        fixedA.bid{value: 5 ether}();

        assertEq(fixedA.highestBidder(), bob, "bob is the new leader");
        assertEq(fixedA.highestBid(), 5 ether);
        // the attacker's 2 ether is just waiting for him; only he is affected
        assertEq(fixedA.pendingReturns(address(attacker)), 2 ether);
    }

    // AFTER FIX: an outbid user gets their money back with withdraw()
    function test_fixed_outbid_user_can_withdraw() public {
        vm.prank(alice);
        fixedA.bid{value: 1 ether}();

        vm.prank(bob);
        fixedA.bid{value: 2 ether}();

        vm.prank(alice);
        fixedA.withdraw();

        assertEq(alice.balance, 10 ether, "alice got her 1 ether back");
        assertEq(fixedA.pendingReturns(alice), 0);

        // withdrawing twice is impossible
        vm.prank(alice);
        vm.expectRevert(bytes("nothing to withdraw"));
        fixedA.withdraw();
    }

    // FUZZ: for any two bids, the outbid amount is always credited correctly
    function testFuzz_fixed_refund_is_credited(uint256 first, uint256 second) public {
        first = bound(first, 1, 5 ether);
        second = bound(second, first + 1, 10 ether);

        vm.prank(alice);
        fixedA.bid{value: first}();

        vm.prank(bob);
        fixedA.bid{value: second}();

        assertEq(fixedA.pendingReturns(alice), first);
        assertEq(fixedA.highestBidder(), bob);
        assertEq(address(fixedA).balance, first + second);
    }
}
