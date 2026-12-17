// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title VulnerableAuction
/// @notice LAB ONLY. Denial of Service: the refund to the previous bidder
/// is PUSHED inside bid(). If that refund fails, nobody can bid anymore.
contract VulnerableAuction {
    address public highestBidder;
    uint256 public highestBid;

    function bid() external payable {
        require(msg.value > highestBid, "bid too low");

        // BUG: we send the money back to the previous leader right here.
        // If the previous leader is a contract that refuses ETH,
        // this call fails and the whole bid() reverts -> auction blocked forever.
        if (highestBidder != address(0)) {
            (bool ok, ) = highestBidder.call{value: highestBid}("");
            require(ok, "refund failed");
        }

        highestBidder = msg.sender;
        highestBid = msg.value;
    }
}
