// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";
import {VulnerableVoucherVault} from "../src/vulnerable/VulnerableVoucherVault.sol";
import {FixedVoucherVault} from "../src/fixed/FixedVoucherVault.sol";

contract SignatureReplayTest is Test {
    VulnerableVoucherVault vulnV;
    VulnerableVoucherVault vulnV2;
    FixedVoucherVault fixedV;
    FixedVoucherVault fixedV2;

    // the owner needs a PRIVATE KEY so the test can sign with it (fake lab key)
    address owner;
    uint256 ownerKey;

    address alice = makeAddr("alice");

    function setUp() public {
        (owner, ownerKey) = makeAddrAndKey("owner");
        vm.deal(owner, 40 ether);

        vm.startPrank(owner);
        vulnV = new VulnerableVoucherVault{value: 10 ether}();
        vulnV2 = new VulnerableVoucherVault{value: 10 ether}();
        fixedV = new FixedVoucherVault{value: 10 ether}();
        fixedV2 = new FixedVoucherVault{value: 10 ether}();
        vm.stopPrank();
    }

    // ---------- helpers: the owner signs a voucher ----------

    function _signVulnerable(address to, uint256 amount) internal view returns (bytes memory) {
        bytes32 hash = keccak256(abi.encodePacked(to, amount));
        bytes32 digest = MessageHashUtils.toEthSignedMessageHash(hash);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ownerKey, digest);
        return abi.encodePacked(r, s, v);
    }

    function _signFixed(FixedVoucherVault vault, address to, uint256 amount, uint256 deadline)
        internal
        view
        returns (bytes memory)
    {
        bytes32 digest = vault.getDigest(to, amount, vault.nonces(to), deadline);
        (uint8 v, bytes32 r, bytes32 s) = vm.sign(ownerKey, digest);
        return abi.encodePacked(r, s, v);
    }

    // ---------- BEFORE FIX ----------

    // The owner gives alice ONE voucher of 1 ether. She uses it 10 times.
    function test_exploit_replay_same_signature_drains_vault() public {
        bytes memory sig = _signVulnerable(alice, 1 ether);

        vm.startPrank(alice);
        for (uint256 i = 0; i < 10; i++) {
            vulnV.claim(alice, 1 ether, sig);
        }
        vm.stopPrank();

        assertEq(address(vulnV).balance, 0, "vault drained");
        assertEq(alice.balance, 10 ether, "alice took 10 ether with a 1 ether voucher");
    }

    // The voucher was meant for vault 1, but it also works on vault 2.
    function test_exploit_cross_contract_replay() public {
        bytes memory sig = _signVulnerable(alice, 1 ether);

        vm.startPrank(alice);
        vulnV.claim(alice, 1 ether, sig);
        vulnV2.claim(alice, 1 ether, sig);
        vm.stopPrank();

        assertEq(alice.balance, 2 ether, "same voucher worked on 2 different contracts");
    }

    // ---------- AFTER FIX ----------

    function test_fixed_honest_claim_works() public {
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory sig = _signFixed(fixedV, alice, 1 ether, deadline);

        vm.prank(alice);
        fixedV.claim(alice, 1 ether, deadline, sig);

        assertEq(alice.balance, 1 ether);
        assertEq(fixedV.nonces(alice), 1, "nonce was used");
    }

    function test_fixed_replay_is_blocked() public {
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory sig = _signFixed(fixedV, alice, 1 ether, deadline);

        vm.startPrank(alice);
        fixedV.claim(alice, 1 ether, deadline, sig);

        // same signature again: the nonce changed, so it no longer matches
        vm.expectRevert(bytes("bad signature"));
        fixedV.claim(alice, 1 ether, deadline, sig);
        vm.stopPrank();

        assertEq(alice.balance, 1 ether, "only 1 ether, not 2");
    }

    function test_fixed_expired_signature_is_rejected() public {
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory sig = _signFixed(fixedV, alice, 1 ether, deadline);

        // jump 2 hours into the future
        vm.warp(block.timestamp + 2 hours);

        vm.prank(alice);
        vm.expectRevert(bytes("expired"));
        fixedV.claim(alice, 1 ether, deadline, sig);
    }

    function test_fixed_cross_contract_replay_is_blocked() public {
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory sig = _signFixed(fixedV, alice, 1 ether, deadline);

        vm.startPrank(alice);
        fixedV.claim(alice, 1 ether, deadline, sig);

        // the domain contains fixedV's address -> invalid on fixedV2
        vm.expectRevert(bytes("bad signature"));
        fixedV2.claim(alice, 1 ether, deadline, sig);
        vm.stopPrank();
    }

    // FUZZ: whatever the amount, a voucher can never be used twice
    function testFuzz_fixed_voucher_used_only_once(uint256 amount) public {
        amount = bound(amount, 1, 5 ether);
        uint256 deadline = block.timestamp + 1 hours;
        bytes memory sig = _signFixed(fixedV, alice, amount, deadline);

        vm.startPrank(alice);
        fixedV.claim(alice, amount, deadline, sig);
        vm.expectRevert(bytes("bad signature"));
        fixedV.claim(alice, amount, deadline, sig);
        vm.stopPrank();

        assertEq(alice.balance, amount);
    }
}
