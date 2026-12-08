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

## Finding 2 - Broken access control in VulnerableTreasury

- Severity: Critical
- Contract: src/vulnerable/VulnerableTreasury.sol
- Description: setOwner() and setFee() have no access check, so any address can call them.
- Impact: An attacker makes himself owner with setOwner(), then calls emergencyWithdraw() and takes all funds. In our test the attacker steals 10 ether and also changes the fee to 100.
- Proof: test_exploit_anyone_can_take_ownership_and_steal in test/AccessControl.t.sol
- Root cause: Missing authorization check on critical functions.
- Fix: src/fixed/FixedTreasury.sol uses OpenZeppelin AccessControl with roles (DEFAULT_ADMIN_ROLE for emergencyWithdraw, FEE_MANAGER_ROLE for setFee). setOwner() was removed and the fee is capped at 10.
- Validation: test_fixed_hacker_cannot_change_fee, test_fixed_hacker_cannot_withdraw, test_fixed_hacker_cannot_give_himself_a_role and the fuzz test pass (attack reverts). test_fixed_admin_can_set_fee_and_withdraw confirms the real admin still works.
- Residual limits: the admin key is a single point of failure (no multisig or timelock).

## Finding 3 - tx.origin (TODO)
## Finding 4 - Signature replay (TODO)
## Finding 5 - Front-running / MEV (TODO)
## Finding 6 - Denial of Service (TODO)

## Slither results (TODO)
