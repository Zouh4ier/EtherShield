// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {MessageHashUtils} from "@openzeppelin/contracts/utils/cryptography/MessageHashUtils.sol";

/// @title VulnerableVoucherVault
/// @notice LAB ONLY. The owner signs "vouchers" off-chain (to, amount).
/// Anyone with a valid voucher can claim it on-chain.
/// BUG: the signed message has no nonce, no expiry and no domain
/// -> the same signature can be replayed again and again.
contract VulnerableVoucherVault {
    address public owner;

    constructor() payable {
        owner = msg.sender;
    }

    function claim(address to, uint256 amount, bytes calldata signature) external {
        // BUG: only (to, amount) are signed.
        // Nothing says "this voucher was already used",
        // nothing says "valid until...", nothing says "only for THIS contract".
        bytes32 hash = keccak256(abi.encodePacked(to, amount));
        bytes32 digest = MessageHashUtils.toEthSignedMessageHash(hash);

        address signer = ECDSA.recover(digest, signature);
        require(signer == owner, "bad signature");

        (bool ok, ) = payable(to).call{value: amount}("");
        require(ok, "transfer failed");
    }
}
