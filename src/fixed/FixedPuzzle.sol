// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title FixedPuzzle
/// @notice Fixed version: commit-reveal.
/// 1. commit(): the player sends only a hash of (player, answer, salt). Nobody can read the answer.
/// 2. reveal(): at least one block later, the player sends the answer and the salt.
/// A copied reveal is useless: the copier has no matching commit (the player's address is inside it),
/// and a commit made after seeing the reveal cannot be revealed in the same block.
contract FixedPuzzle {
    struct Commit {
        bytes32 hash;
        uint256 blockNumber;
    }

    bytes32 public immutable answerHash;
    bool public solved;
    mapping(address => Commit) public commits;

    constructor(bytes32 _answerHash) payable {
        answerHash = _answerHash;
    }

    /// @notice Step 1: publish only the hash. It hides the answer.
    function commit(bytes32 commitment) external {
        require(!solved, "already solved");
        commits[msg.sender] = Commit(commitment, block.number);
    }

    /// @notice Step 2: reveal the answer in a LATER block.
    function reveal(string calldata answer, bytes32 salt) external {
        require(!solved, "already solved");

        Commit memory c = commits[msg.sender];
        require(c.blockNumber != 0, "no commit");
        require(block.number > c.blockNumber, "reveal too early");

        // the commitment contains msg.sender -> a copied commit or reveal does not match
        require(computeCommitment(msg.sender, answer, salt) == c.hash, "commit mismatch");
        require(keccak256(abi.encodePacked(answer)) == answerHash, "wrong answer");

        solved = true;
        (bool ok, ) = payable(msg.sender).call{value: address(this).balance}("");
        require(ok, "transfer failed");
    }

    /// @notice Helper: the hash a player must commit (computed off-chain in real life).
    function computeCommitment(address player, string calldata answer, bytes32 salt)
        public
        pure
        returns (bytes32)
    {
        return keccak256(abi.encode(player, answer, salt));
    }
}
