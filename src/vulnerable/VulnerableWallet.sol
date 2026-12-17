// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title VulnerableWallet
/// @notice LAB ONLY. Uses tx.origin for authentication -> phishing.
contract VulnerableWallet {
    address public owner;

    constructor() payable {
        owner = msg.sender;
    }

    function deposit() external payable {}

    function transfer(address payable to, uint256 amount) external {
        // BUG: tx.origin = who STARTED the transaction,
        // not who is calling this function right now.
        require(tx.origin == owner, "not owner");
        (bool ok, ) = to.call{value: amount}("");
        require(ok, "transfer failed");
    }
}
