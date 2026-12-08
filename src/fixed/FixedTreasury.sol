// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

/// @title FixedTreasury
/// @notice Fixed version using OpenZeppelin roles.
/// - DEFAULT_ADMIN_ROLE can withdraw and manage roles
/// - FEE_MANAGER_ROLE can change the fee (capped at 10)
contract FixedTreasury is AccessControl {
    bytes32 public constant FEE_MANAGER_ROLE = keccak256("FEE_MANAGER_ROLE");

    uint256 public feePercent;

    constructor() {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(FEE_MANAGER_ROLE, msg.sender);
        feePercent = 1;
    }

    function deposit() external payable {}

    function setFee(uint256 newFee) external onlyRole(FEE_MANAGER_ROLE) {
        require(newFee <= 10, "fee too high");
        feePercent = newFee;
    }

    function emergencyWithdraw() external onlyRole(DEFAULT_ADMIN_ROLE) {
        (bool ok, ) = payable(msg.sender).call{value: address(this).balance}("");
        require(ok, "transfer failed");
    }
}
