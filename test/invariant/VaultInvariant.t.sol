// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {FixedVault} from "../../src/fixed/FixedVault.sol";

/// @notice Random deposits and withdrawals on the fixed (reentrancy-safe) vault.
contract VaultHandler is Test {
    FixedVault public vault;
    address[] public actors;

    constructor(FixedVault _vault) {
        vault = _vault;
        actors.push(makeAddr("alice"));
        actors.push(makeAddr("bob"));
        actors.push(makeAddr("carol"));
    }

    function deposit(uint256 actorSeed, uint256 amount) external {
        address actor = actors[actorSeed % actors.length];
        amount = bound(amount, 1, 100 ether);
        vm.deal(actor, actor.balance + amount);
        vm.prank(actor);
        vault.deposit{value: amount}();
    }

    function withdraw(uint256 actorSeed) external {
        address actor = actors[actorSeed % actors.length];
        if (vault.balances(actor) == 0) return;
        vm.prank(actor);
        vault.withdraw();
    }

    function actorCount() external view returns (uint256) {
        return actors.length;
    }
}

contract VaultInvariantTest is Test {
    FixedVault vault;
    VaultHandler handler;

    function setUp() public {
        vault = new FixedVault();
        handler = new VaultHandler(vault);
        targetContract(address(handler));
    }

    /// The vault always holds exactly the sum of all user balances (solvency).
    function invariant_vault_is_solvent() public view {
        uint256 total;
        for (uint256 i = 0; i < handler.actorCount(); i++) {
            total += vault.balances(handler.actors(i));
        }
        assertEq(address(vault).balance, total);
    }
}
