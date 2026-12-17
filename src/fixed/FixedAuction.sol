// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title FixedAuction
/// @notice Fixed version: "pull payments". bid() never sends ETH.
/// Outbid users withdraw their own money later with withdraw().
contract FixedAuction {
    address public highestBidder;
    uint256 public highestBid;

    // how much each outbid user can take back
    mapping(address => uint256) public pendingReturns;

    function bid() external payable {
        require(msg.value > highestBid, "bid too low");

        // FIX: no external call here. We only write down what we owe.
        if (highestBidder != address(0)) {
            pendingReturns[highestBidder] += highestBid;
        }

        highestBidder = msg.sender;
        highestBid = msg.value;
    }

    function withdraw() external {
        uint256 amount = pendingReturns[msg.sender];
        require(amount > 0, "nothing to withdraw");

        // Checks-Effects-Interactions: set to 0 BEFORE sending (no reentrancy)
        pendingReturns[msg.sender] = 0;

        (bool ok, ) = msg.sender.call{value: amount}("");
        require(ok, "withdraw failed");
    }
}
