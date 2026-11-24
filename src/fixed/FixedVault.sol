// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/// @title FixedVault
/// @notice Fixed version: Checks-Effects-Interactions + ReentrancyGuard.
contract FixedVault is ReentrancyGuard {
    mapping(address => uint256) public balances;

    function deposit() external payable {
        balances[msg.sender] += msg.value;
    }

    function withdraw() external nonReentrant {
        // CHECK
        uint256 amount = balances[msg.sender];
        require(amount > 0, "no balance");

        // EFFECT
        balances[msg.sender] = 0;

        // INTERACTION
        (bool ok, ) = msg.sender.call{value: amount}("");
        require(ok, "transfer failed");
    }

    function totalBalance() external view returns (uint256) {
        return address(this).balance;
    }
}
