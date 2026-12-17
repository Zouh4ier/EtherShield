// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title FixedWallet
/// @notice Fixed version: authentication uses msg.sender instead of tx.origin.
contract FixedWallet {
    address public owner;

    constructor() payable {
        owner = msg.sender;
    }

    function deposit() external payable {}

    function transfer(address payable to, uint256 amount) external {
        // FIX: msg.sender = the direct caller. If the owner is tricked into
        // calling a malicious contract, msg.sender is that contract -> rejected.
        require(msg.sender == owner, "not owner");
        (bool ok, ) = to.call{value: amount}("");
        require(ok, "transfer failed");
    }
}
