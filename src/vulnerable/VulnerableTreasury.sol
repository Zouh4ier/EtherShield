// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title VulnerableTreasury
/// @notice LAB ONLY. Intentionally broken access control:
/// setOwner() and setFee() can be called by ANYONE.
contract VulnerableTreasury {
    address public owner;
    uint256 public feePercent;

    constructor() {
        owner = msg.sender;
        feePercent = 1;
    }

    function deposit() external payable {}

    // BUG: no check on who calls this
    function setOwner(address newOwner) external {
        owner = newOwner;
    }

    // BUG: no check on who calls this
    function setFee(uint256 newFee) external {
        feePercent = newFee;
    }

    function emergencyWithdraw() external {
        require(msg.sender == owner, "not owner");
        (bool ok, ) = payable(msg.sender).call{value: address(this).balance}("");
        require(ok, "transfer failed");
    }
}
