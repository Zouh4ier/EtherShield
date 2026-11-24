// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {VulnerableVault} from "../src/vulnerable/VulnerableVault.sol";
import {FixedVault} from "../src/fixed/FixedVault.sol";
import {ReentrancyAttacker} from "../src/attackers/ReentrancyAttacker.sol";

contract ReentrancyTest is Test {
    VulnerableVault vulnVault;
    FixedVault fixedVault;

    address victim = makeAddr("victim");
    address hacker = makeAddr("hacker");

    function setUp() public {
        vulnVault = new VulnerableVault();
        fixedVault = new FixedVault();

        vm.deal(victim, 20 ether);
        vm.deal(hacker, 2 ether);

        vm.startPrank(victim);
        vulnVault.deposit{value: 10 ether}();
        fixedVault.deposit{value: 10 ether}();
        vm.stopPrank();
    }

    // BEFORE FIX: attacker deposits 1 ether and drains everything
    function test_exploit_drains_vulnerable_vault() public {
        vm.startPrank(hacker);
        ReentrancyAttacker attacker = new ReentrancyAttacker(address(vulnVault));
        attacker.attack{value: 1 ether}();
        vm.stopPrank();

        assertEq(address(vulnVault).balance, 0, "vault should be drained");
        assertEq(address(attacker).balance, 11 ether, "attacker stole victim funds");
    }

    // AFTER FIX: same attack fails and victim funds are safe
    function test_fixed_vault_blocks_attack() public {
        vm.startPrank(hacker);
        ReentrancyAttacker attacker = new ReentrancyAttacker(address(fixedVault));
        vm.expectRevert();
        attacker.attack{value: 1 ether}();
        vm.stopPrank();

        assertEq(address(fixedVault).balance, 10 ether, "victim funds intact");
    }

    // Non-regression: honest users can still deposit and withdraw
    function test_fixed_vault_honest_withdraw() public {
        uint256 before = victim.balance;
        vm.prank(victim);
        fixedVault.withdraw();
        assertEq(victim.balance, before + 10 ether);
        assertEq(fixedVault.balances(victim), 0);
    }

    // Fuzzing: any amount deposited can be fully withdrawn
    function testFuzz_fixed_deposit_withdraw(uint96 rawAmount) public {
        uint256 amount = bound(uint256(rawAmount), 1, 100 ether);
        address user = makeAddr("fuzzUser");
        vm.deal(user, amount);

        vm.startPrank(user);
        fixedVault.deposit{value: amount}();
        fixedVault.withdraw();
        vm.stopPrank();

        assertEq(user.balance, amount);
    }
}
