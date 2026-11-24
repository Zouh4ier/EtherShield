# EtherShield - Audit Report

## Finding 1 - Reentrancy in VulnerableVault.withdraw()

- Severity: Critical
- Contract: src/vulnerable/VulnerableVault.sol
- Description: withdraw() sends ETH to msg.sender before setting the user's balance to 0. A malicious contract can re-enter withdraw() from its receive() function and withdraw repeatedly.
- Impact: Total loss of all funds in the vault. In our test, an attacker deposits 1 ether and steals 10 ether from another user.
- Proof: test_exploit_drains_vulnerable_vault in test/Reentrancy.t.sol
- Root cause: Checks-Effects-Interactions pattern not respected (external call before state update).
- Fix: src/fixed/FixedVault.sol - balance is zeroed before the call, and the function uses OpenZeppelin ReentrancyGuard (nonReentrant).
- Validation: test_fixed_vault_blocks_attack passes (attack reverts), test_fixed_vault_honest_withdraw and testFuzz_fixed_deposit_withdraw confirm normal behaviour.
- Residual limits: only this vault logic is covered; no cross-contract reentrancy tested yet.

## Finding 2 - Access control (TODO)
## Finding 3 - tx.origin (TODO)
## Finding 4 - Signature replay (TODO)
## Finding 5 - Front-running / MEV (TODO)
## Finding 6 - Denial of Service (TODO)

## Slither results (TODO)
