// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title VulnerablePuzzle
/// @notice LAB ONLY. Front-running: the first person to send the right answer
/// wins the reward. But every transaction waits in the public mempool before
/// being mined, so a bot can copy the answer and get mined first.
contract VulnerablePuzzle {
    bytes32 public immutable answerHash;
    bool public solved;

    constructor(bytes32 _answerHash) payable {
        answerHash = _answerHash;
    }

    function solve(string calldata answer) external {
        require(!solved, "already solved");

        // BUG: the answer is sent in clear text. Anyone who sees this
        // transaction in the mempool can copy it and pay more gas to pass first.
        require(keccak256(abi.encodePacked(answer)) == answerHash, "wrong answer");

        solved = true;
        (bool ok, ) = payable(msg.sender).call{value: address(this).balance}("");
        require(ok, "transfer failed");
    }
}
