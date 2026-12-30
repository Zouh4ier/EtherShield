// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {VulnerablePuzzle} from "../src/vulnerable/VulnerablePuzzle.sol";
import {FixedPuzzle} from "../src/fixed/FixedPuzzle.sol";

/// In a Foundry test, transactions run one after the other, in the order we write them.
/// To simulate front-running, we simply execute the bot's copied transaction BEFORE
/// the victim's one, exactly like a block producer would order them when the bot pays more gas.
contract FrontRunningTest is Test {
    VulnerablePuzzle vulnP;
    FixedPuzzle fixedP;

    string constant ANSWER = "ethershield";
    bytes32 constant SALT = keccak256("alice secret salt");

    address alice = makeAddr("alice");
    address bot = makeAddr("bot");

    function setUp() public {
        bytes32 answerHash = keccak256(abi.encodePacked(ANSWER));
        vm.deal(address(this), 20 ether);
        vulnP = new VulnerablePuzzle{value: 10 ether}(answerHash);
        fixedP = new FixedPuzzle{value: 10 ether}(answerHash);
    }

    // ---------- BEFORE FIX ----------

    // Alice finds the answer. Her transaction waits in the mempool, the bot copies it
    // with a higher gas price and is mined first.
    function test_exploit_bot_steals_reward_by_copying_answer() public {
        // 1. the bot's copy (higher gas price) is executed first
        vm.txGasPrice(100 gwei);
        vm.prank(bot);
        vulnP.solve(ANSWER);

        // 2. Alice's original transaction is executed second, and fails
        vm.txGasPrice(10 gwei);
        vm.prank(alice);
        vm.expectRevert(bytes("already solved"));
        vulnP.solve(ANSWER);

        assertEq(bot.balance, 10 ether, "bot stole the reward");
        assertEq(alice.balance, 0, "alice, who solved it, gets nothing");
    }

    // ---------- AFTER FIX ----------

    function _aliceCommits() internal {
        bytes32 commitment = fixedP.computeCommitment(alice, ANSWER, SALT);
        vm.prank(alice);
        fixedP.commit(commitment);
    }

    function test_fixed_honest_commit_reveal_works() public {
        _aliceCommits();
        vm.roll(block.number + 1); // next block

        vm.prank(alice);
        fixedP.reveal(ANSWER, SALT);

        assertEq(alice.balance, 10 ether, "alice gets her reward");
        assertTrue(fixedP.solved());
    }

    function test_fixed_reveal_in_same_block_is_rejected() public {
        _aliceCommits();

        vm.prank(alice);
        vm.expectRevert(bytes("reveal too early"));
        fixedP.reveal(ANSWER, SALT);
    }

    // The bot copies Alice's reveal (answer + salt) but has no commit.
    function test_fixed_bot_copying_reveal_fails() public {
        _aliceCommits();
        vm.roll(block.number + 1);

        vm.prank(bot);
        vm.expectRevert(bytes("no commit"));
        fixedP.reveal(ANSWER, SALT);

        vm.prank(alice);
        fixedP.reveal(ANSWER, SALT);
        assertEq(alice.balance, 10 ether, "alice still wins");
        assertEq(bot.balance, 0);
    }

    // The bot copies Alice's commit hash, then her reveal. The hash contains Alice's
    // address, so it does not match the bot.
    function test_fixed_bot_copying_commit_fails() public {
        bytes32 aliceCommitment = fixedP.computeCommitment(alice, ANSWER, SALT);
        vm.prank(alice);
        fixedP.commit(aliceCommitment);
        vm.prank(bot);
        fixedP.commit(aliceCommitment); // copied from the mempool
        vm.roll(block.number + 1);

        vm.prank(bot);
        vm.expectRevert(bytes("commit mismatch"));
        fixedP.reveal(ANSWER, SALT);

        vm.prank(alice);
        fixedP.reveal(ANSWER, SALT);
        assertEq(alice.balance, 10 ether, "alice still wins");
    }

    // The bot sees Alice's reveal, makes its OWN valid commit and tries to reveal
    // in the same block, before Alice. Too early.
    function test_fixed_bot_late_commit_cannot_jump_ahead() public {
        _aliceCommits();
        vm.roll(block.number + 1);

        // Alice's reveal is now in the mempool; the bot reacts in this same block
        bytes32 botCommitment = fixedP.computeCommitment(bot, ANSWER, bytes32("bot salt"));
        vm.startPrank(bot);
        fixedP.commit(botCommitment);
        vm.expectRevert(bytes("reveal too early"));
        fixedP.reveal(ANSWER, bytes32("bot salt"));
        vm.stopPrank();

        vm.prank(alice);
        fixedP.reveal(ANSWER, SALT);
        assertEq(alice.balance, 10 ether, "alice still wins");
    }

    // FUZZ: whoever the stranger is, copying Alice's commit and reveal never works
    function testFuzz_fixed_stranger_cannot_use_alice_commit(address stranger) public {
        vm.assume(stranger != alice && stranger != address(0));
        bytes32 aliceCommitment = fixedP.computeCommitment(alice, ANSWER, SALT);

        vm.prank(stranger);
        fixedP.commit(aliceCommitment);
        vm.roll(block.number + 1);

        vm.prank(stranger);
        vm.expectRevert(bytes("commit mismatch"));
        fixedP.reveal(ANSWER, SALT);
    }
}
