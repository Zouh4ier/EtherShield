// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {VulnerableWallet} from "../src/vulnerable/VulnerableWallet.sol";
import {FixedWallet} from "../src/fixed/FixedWallet.sol";
import {TxOriginAttacker} from "../src/attackers/TxOriginAttacker.sol";

contract TxOriginTest is Test {
    VulnerableWallet vulnW;
    FixedWallet fixedW;

    address owner = makeAddr("owner");
    address hacker = makeAddr("hacker");
    address bob = makeAddr("bob");

    function setUp() public {
        vm.deal(owner, 20 ether);
        vm.startPrank(owner);
        vulnW = new VulnerableWallet{value: 10 ether}();
        fixedW = new FixedWallet{value: 10 ether}();
        vm.stopPrank();
    }

    // BEFORE FIX: the owner clicks the bait and the wallet is drained
    function test_exploit_phishing_drains_vulnerable_wallet() public {
        vm.prank(hacker);
        TxOriginAttacker attacker = new TxOriginAttacker(address(vulnW));

        // vm.prank(owner, owner) sets BOTH msg.sender AND tx.origin to owner
        vm.prank(owner, owner);
        attacker.claimReward();

        assertEq(address(vulnW).balance, 0, "wallet should be drained");
        assertEq(hacker.balance, 10 ether, "hacker should have stolen 10 ether");
    }

    // AFTER FIX: the same trick fails
    function test_fixed_wallet_blocks_phishing() public {
        vm.prank(hacker);
        TxOriginAttacker attacker = new TxOriginAttacker(address(fixedW));

        vm.prank(owner, owner);
        vm.expectRevert(bytes("not owner"));
        attacker.claimReward();

        assertEq(address(fixedW).balance, 10 ether, "funds should be safe");
        assertEq(hacker.balance, 0, "hacker should get nothing");
    }

    // AFTER FIX: the real owner can still use the wallet normally
    function test_fixed_owner_can_still_transfer() public {
        vm.prank(owner);
        fixedW.transfer(payable(bob), 1 ether);

        assertEq(bob.balance, 1 ether, "bob should receive 1 ether");
        assertEq(address(fixedW).balance, 9 ether, "wallet should have 9 ether left");
    }
}
