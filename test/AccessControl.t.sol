// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {VulnerableTreasury} from "../src/vulnerable/VulnerableTreasury.sol";
import {FixedTreasury} from "../src/fixed/FixedTreasury.sol";

contract AccessControlTest is Test {
    VulnerableTreasury vulnT;
    FixedTreasury fixedT;

    address admin = makeAddr("admin");
    address victim = makeAddr("victim");
    address hacker = makeAddr("hacker");

    function setUp() public {
        vm.startPrank(admin);
        vulnT = new VulnerableTreasury();
        fixedT = new FixedTreasury();
        vm.stopPrank();

        vm.deal(victim, 20 ether);
        vm.startPrank(victim);
        vulnT.deposit{value: 10 ether}();
        fixedT.deposit{value: 10 ether}();
        vm.stopPrank();
    }

    // BEFORE FIX: anyone becomes owner and steals everything
    function test_exploit_anyone_can_take_ownership_and_steal() public {
        vm.startPrank(hacker);
        vulnT.setOwner(hacker);
        vulnT.setFee(100);
        vulnT.emergencyWithdraw();
        vm.stopPrank();

        assertEq(vulnT.owner(), hacker, "hacker is now owner");
        assertEq(vulnT.feePercent(), 100, "hacker changed the fee");
        assertEq(address(vulnT).balance, 0, "treasury drained");
        assertEq(hacker.balance, 10 ether, "hacker stole 10 ether");
    }

    // AFTER FIX: the same attack is rejected
    function test_fixed_hacker_cannot_change_fee() public {
        vm.prank(hacker);
        vm.expectRevert();
        fixedT.setFee(100);

        assertEq(fixedT.feePercent(), 1);
    }

    function test_fixed_hacker_cannot_withdraw() public {
        vm.prank(hacker);
        vm.expectRevert();
        fixedT.emergencyWithdraw();

        assertEq(address(fixedT).balance, 10 ether, "funds intact");
    }

    function test_fixed_hacker_cannot_give_himself_a_role() public {
        bytes32 role = fixedT.FEE_MANAGER_ROLE();
        vm.prank(hacker);
        vm.expectRevert();
        fixedT.grantRole(role, hacker);
    }

    // Non-regression: the real admin can still do the job
    function test_fixed_admin_can_set_fee_and_withdraw() public {
        vm.startPrank(admin);
        fixedT.setFee(5);
        assertEq(fixedT.feePercent(), 5);

        fixedT.emergencyWithdraw();
        vm.stopPrank();

        assertEq(admin.balance, 10 ether);
    }

    function test_fixed_fee_is_capped() public {
        vm.prank(admin);
        vm.expectRevert();
        fixedT.setFee(11);
    }

    // Fuzzing: nobody except the admin can change the fee
    function testFuzz_fixed_random_caller_cannot_set_fee(address caller, uint256 fee) public {
        vm.assume(caller != admin);
        vm.prank(caller);
        vm.expectRevert();
        fixedT.setFee(fee);
    }
}
