// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ECDSA} from "@openzeppelin/contracts/utils/cryptography/ECDSA.sol";
import {EIP712} from "@openzeppelin/contracts/utils/cryptography/EIP712.sol";

/// @title FixedVoucherVault
/// @notice Fixed version. The signed voucher now contains:
/// - a nonce      -> each voucher can be used only once
/// - a deadline   -> the voucher expires
/// - an EIP-712 domain (name, version, chainId, this contract's address)
///                -> the voucher only works on THIS contract on THIS chain
contract FixedVoucherVault is EIP712 {
    bytes32 public constant CLAIM_TYPEHASH =
        keccak256("Claim(address to,uint256 amount,uint256 nonce,uint256 deadline)");

    address public owner;
    mapping(address => uint256) public nonces;

    constructor() payable EIP712("EtherShieldVault", "1") {
        owner = msg.sender;
    }

    function claim(address to, uint256 amount, uint256 deadline, bytes calldata signature) external {
        // FIX 1: expiry
        require(block.timestamp <= deadline, "expired");

        // FIX 2 + 3: the nonce and the domain are part of what was signed
        bytes32 digest = getDigest(to, amount, nonces[to], deadline);
        address signer = ECDSA.recover(digest, signature);
        require(signer == owner, "bad signature");

        // FIX 2: burn the nonce BEFORE sending ETH -> the same signature is now invalid
        nonces[to]++;

        (bool ok, ) = payable(to).call{value: amount}("");
        require(ok, "transfer failed");
    }

    /// @notice The exact hash the owner must sign (EIP-712 typed data).
    function getDigest(address to, uint256 amount, uint256 nonce, uint256 deadline)
        public
        view
        returns (bytes32)
    {
        bytes32 structHash = keccak256(abi.encode(CLAIM_TYPEHASH, to, amount, nonce, deadline));
        return _hashTypedDataV4(structHash);
    }
}
