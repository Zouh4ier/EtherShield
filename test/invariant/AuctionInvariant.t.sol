// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {FixedAuction} from "../../src/fixed/FixedAuction.sol";

/// @notice The "handler" is the only thing the fuzzer calls. It turns random numbers
/// into realistic actions (bid / withdraw) by a small group of users.
contract AuctionHandler is Test {
    FixedAuction public auction;
    address[] public actors;
    uint256 public maxBidSeen; // "ghost variable": remembers the biggest bid ever made

    constructor(FixedAuction _auction) {
        auction = _auction;
        actors.push(makeAddr("alice"));
        actors.push(makeAddr("bob"));
        actors.push(makeAddr("carol"));
    }

    function bid(uint256 actorSeed, uint256 amount) external {
        address actor = actors[actorSeed % actors.length];
        // always a valid bid: higher than the current one
        amount = bound(amount, auction.highestBid() + 1, auction.highestBid() + 10 ether);
        vm.deal(actor, actor.balance + amount);
        vm.prank(actor);
        auction.bid{value: amount}();
        if (amount > maxBidSeen) maxBidSeen = amount;
    }

    function withdraw(uint256 actorSeed) external {
        address actor = actors[actorSeed % actors.length];
        if (auction.pendingReturns(actor) == 0) return; // nothing to do
        vm.prank(actor);
        auction.withdraw();
    }

    function actorCount() external view returns (uint256) {
        return actors.length;
    }
}

/// @notice Invariant tests: after ANY random sequence of bids and withdrawals,
/// these properties must ALWAYS be true.
contract AuctionInvariantTest is Test {
    FixedAuction auction;
    AuctionHandler handler;

    function setUp() public {
        auction = new FixedAuction();
        handler = new AuctionHandler(auction);
        targetContract(address(handler)); // the fuzzer only calls the handler
    }

    /// The contract holds exactly: the current highest bid + everything it owes.
    /// No ETH is ever lost or created.
    function invariant_balance_equals_highest_bid_plus_debts() public view {
        uint256 owed;
        for (uint256 i = 0; i < handler.actorCount(); i++) {
            owed += auction.pendingReturns(handler.actors(i));
        }
        assertEq(address(auction).balance, auction.highestBid() + owed);
    }

    /// The highest bid can only go up: it always equals the biggest bid ever made.
    /// (withdraw() must never change the auction state)
    function invariant_highest_bid_never_decreases() public view {
        assertEq(auction.highestBid(), handler.maxBidSeen());
    }
}
