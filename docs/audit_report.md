# EtherShield - Audit Report

## 1. Summary

| # | Vulnerability | Contract | Severity | Exploit test | Status |
|---|---------------|----------|----------|--------------|--------|
| 1 | Reentrancy | VulnerableVault | Critical | test_exploit_drains_vulnerable_vault | Fixed (FixedVault) |
| 2 | Broken access control | VulnerableTreasury | Critical | test_exploit_anyone_can_take_ownership_and_steal | Fixed (FixedTreasury) |
| 3 | tx.origin authentication | VulnerableWallet | High | test_exploit_phishing_drains_vulnerable_wallet | Fixed (FixedWallet) |
| 4 | Signature replay | VulnerableVoucherVault | Critical | test_exploit_replay_same_signature_drains_vault | Fixed (FixedVoucherVault) |
| 5 | Front-running / MEV | VulnerablePuzzle | High | test_exploit_bot_steals_reward_by_copying_answer | Fixed (FixedPuzzle) |
| 6 | Denial of service | VulnerableAuction | High | test_exploit_attacker_blocks_auction | Fixed (FixedAuction) |

All 6 exploits succeed against the vulnerable contracts and fail against the fixed ones. Every fixed contract also has a test proving that honest use still works.

## 2. Scope and methodology

- Scope: every contract in src/vulnerable, src/fixed and src/attackers. Local Anvil network only, fake funds, Anvil test keys only.
- Tools: Foundry (forge, anvil, cast), Solidity ^0.8.20, OpenZeppelin Contracts v5, Slither 0.11.
- Method for each vulnerability:
  1. write an intentionally vulnerable contract;
  2. write a Forge test that reproduces the attack and checks the damage (balances, state);
  3. write a fixed contract and tests showing the same attack now reverts and normal use still works;
  4. add fuzz tests (random inputs) and invariant tests (random sequences of calls) on the fixed contracts;
  5. run Slither and classify each result as a confirmed vulnerability, an accepted risk or a false positive.
- Severity scale: Critical = direct loss of all funds without user mistake; High = loss of funds or permanent blocking under realistic conditions; Medium / Low / Informational for the Slither classification.

## 3. Findings

### Finding 1 - Reentrancy in VulnerableVault.withdraw()

- Severity: Critical
- Contract: src/vulnerable/VulnerableVault.sol
- Description: withdraw() sends ETH to msg.sender before setting the user's balance to 0. A malicious contract can re-enter withdraw() from its receive() function and withdraw repeatedly.
- Impact: Total loss of all funds in the vault. In our test, an attacker deposits 1 ether and steals 10 ether from another user.
- Proof: test_exploit_drains_vulnerable_vault in test/Reentrancy.t.sol
- Root cause: Checks-Effects-Interactions pattern not respected (external call before state update).
- Fix: src/fixed/FixedVault.sol - balance is zeroed before the call, and the function uses OpenZeppelin ReentrancyGuard (nonReentrant).
- Validation: test_fixed_vault_blocks_attack passes (attack reverts), test_fixed_vault_honest_withdraw and testFuzz_fixed_deposit_withdraw confirm normal behaviour.
- Residual limits: only this vault logic is covered; no cross-contract reentrancy tested yet.

### Finding 2 - Broken access control in VulnerableTreasury

- Severity: Critical
- Contract: src/vulnerable/VulnerableTreasury.sol
- Description: setOwner() and setFee() have no access check, so any address can call them.
- Impact: An attacker makes himself owner with setOwner(), then calls emergencyWithdraw() and takes all funds. In our test the attacker steals 10 ether and also changes the fee to 100.
- Proof: test_exploit_anyone_can_take_ownership_and_steal in test/AccessControl.t.sol
- Root cause: Missing authorization check on critical functions.
- Fix: src/fixed/FixedTreasury.sol uses OpenZeppelin AccessControl with roles (DEFAULT_ADMIN_ROLE for emergencyWithdraw, FEE_MANAGER_ROLE for setFee). setOwner() was removed and the fee is capped at 10.
- Validation: test_fixed_hacker_cannot_change_fee, test_fixed_hacker_cannot_withdraw, test_fixed_hacker_cannot_give_himself_a_role and the fuzz test pass (attack reverts). test_fixed_admin_can_set_fee_and_withdraw confirms the real admin still works.
- Residual limits: the admin key is a single point of failure (no multisig or timelock).

### Finding 3 - tx.origin authentication in VulnerableWallet

- Severity: High
- Contract: src/vulnerable/VulnerableWallet.sol
- Description: transfer() checks `tx.origin == owner`. tx.origin is the account that started the transaction, not the direct caller. If the owner is tricked into calling a malicious contract, that contract can call transfer() and the check still passes.
- Impact: Phishing. A malicious contract (TxOriginAttacker, "claimReward") drains the whole wallet as soon as the owner interacts with it. In our test the hacker steals 10 ether.
- Proof: test_exploit_phishing_drains_vulnerable_wallet in test/TxOrigin.t.sol
- Root cause: Using tx.origin for authorization instead of msg.sender.
- Fix: src/fixed/FixedWallet.sol checks `msg.sender == owner`. When the call passes through the attacker contract, msg.sender is the attacker, so the call reverts with "not owner".
- Validation: test_fixed_wallet_blocks_phishing passes (attack reverts, funds stay in the wallet). test_fixed_owner_can_still_transfer confirms the real owner can still send funds.
- Residual limits: the owner can still be tricked into signing a direct transfer to the attacker (social engineering); a single owner key remains a single point of failure.

### Finding 4 - Signature replay in VulnerableVoucherVault.claim()

- Severity: Critical
- Contract: src/vulnerable/VulnerableVoucherVault.sol
- Description: claim() accepts a voucher signed by the owner over (to, amount) only. The signed message has no nonce, no expiry and no domain separation, so a valid signature stays valid forever and on any contract that uses the same format.
- Impact: (1) Same-contract replay: a 1 ether voucher is reused 10 times and drains the whole 10 ether vault. (2) Cross-contract replay: the same voucher also pays on a second vault owned by the same signer.
- Proof: test_exploit_replay_same_signature_drains_vault and test_exploit_cross_contract_replay in test/SignatureReplay.t.sol
- Root cause: The signature does not bind the message to a single use (nonce), a time window (deadline) or a specific contract and chain (domain).
- Fix: src/fixed/FixedVoucherVault.sol uses OpenZeppelin EIP712 typed data: Claim(to, amount, nonce, deadline). The domain includes name, version, chainId and the contract address. The nonce is incremented before the ETH transfer, and expired vouchers are rejected. OpenZeppelin ECDSA also rejects malleable signatures.
- Validation: test_fixed_replay_is_blocked, test_fixed_expired_signature_is_rejected and test_fixed_cross_contract_replay_is_blocked pass (all revert). test_fixed_honest_claim_works confirms normal use. testFuzz_fixed_voucher_used_only_once checks 256 random amounts.
- Residual limits: the owner cannot cancel a voucher before its deadline (no revoke function); if the owner's private key is stolen, the attacker can sign any voucher; a pending claim transaction can still be front-run, but the funds always go to the signed "to" address.

### Finding 5 - Front-running in VulnerablePuzzle.solve()

- Severity: High
- Contract: src/vulnerable/VulnerablePuzzle.sol
- Description: solve() pays the reward to the first caller who sends the correct answer, and the answer is sent in clear text. Pending transactions are public in the mempool, so anyone can copy the answer and submit it with a higher gas price to be executed first.
- Impact: The person who solved the puzzle loses the reward to a bot. In our test the bot takes the 10 ether reward and Alice's transaction reverts with "already solved". This is a form of MEV (value extracted by reordering transactions).
- Proof: test_exploit_bot_steals_reward_by_copying_answer in test/FrontRunning.t.sol
- Root cause: A secret that gives a reward is published in a pending transaction, and the outcome depends only on transaction order.
- Fix: src/fixed/FixedPuzzle.sol uses commit-reveal. The player first commits keccak256(player, answer, salt), then reveals the answer and the salt at least one block later. The player's address in the commitment makes a copied commit or reveal useless, the salt prevents guessing the answer from the commitment, and the one-block delay prevents a late commit from being revealed before the honest player.
- Validation: test_fixed_bot_copying_reveal_fails ("no commit"), test_fixed_bot_copying_commit_fails ("commit mismatch"), test_fixed_bot_late_commit_cannot_jump_ahead and test_fixed_reveal_in_same_block_is_rejected ("reveal too early") pass. test_fixed_honest_commit_reveal_works confirms normal use, and testFuzz_fixed_stranger_cannot_use_alice_commit checks 256 random attacker addresses.
- Residual limits: two transactions are needed (more gas, worse UX); a block producer could still censor or delay a reveal; other MEV attacks such as sandwich attacks on DEX swaps need different defences (slippage limits, deadlines, private transaction relays).

### Finding 6 - Denial of Service in VulnerableAuction.bid()

- Severity: High
- Contract: src/vulnerable/VulnerableAuction.sol
- Description: bid() refunds the previous highest bidder with an external call and requires it to succeed. If the previous bidder is a contract that rejects ETH, every new bid reverts.
- Impact: The auction is blocked forever. The attacker (DoSAttacker) wins with a low bid of 2 ether while honest users offering 5 ether are rejected. No funds are stolen, but the contract becomes unusable.
- Proof: test_exploit_attacker_blocks_auction in test/DoS.t.sol
- Root cause: "Push" payment: a critical operation depends on the success of an external call to an address controlled by a user.
- Fix: src/fixed/FixedAuction.sol uses the pull-payment pattern. bid() only records the amount owed in pendingReturns; each user withdraws their own funds with withdraw(), which follows Checks-Effects-Interactions.
- Validation: test_fixed_auction_keeps_working passes (bob outbids the attacker), test_fixed_outbid_user_can_withdraw confirms refunds work and cannot be claimed twice, testFuzz_fixed_refund_is_credited checks 256 random bid pairs.
- Residual limits: users must call withdraw() themselves (worse UX); the auction has no end time or winner payout in this lab version; DoS by gas exhaustion (unbounded loops) is not covered.

## 4. Slither static analysis

Command (run from the project root):

    slither . --filter-paths "lib|test|script"

Slither 0.11.6 ran 102 detectors and reported 43 results. The full raw output is in docs/slither_report.md. Classification:

| Detector (Slither impact) | Results | Verdict | Explanation |
|---------------------------|---------|---------|-------------|
| reentrancy-eth (High) | VulnerableVault.withdraw() | Confirmed - Finding 1 | External call before the balance is set to 0. |
| reentrancy-eth (High) | VulnerableAuction.bid() | Confirmed pattern - exploited as Finding 6 | The state is written after the refund call (CEI violation). The exploitable impact is the DoS; re-entering bid() is not profitable for an attacker. |
| tx-origin (Medium) | VulnerableWallet.transfer() | Confirmed - Finding 3 | Slither has a dedicated detector for tx.origin authorization. |
| arbitrary-send-eth (High) | VulnerableVoucherVault.claim() | Confirmed - Finding 4 | ETH is sent to an address given by the caller; because the signature can be replayed, anyone can trigger it repeatedly. |
| arbitrary-send-eth (High) | VulnerableWallet.transfer() | Related to Finding 3 | Sending to any address is the wallet's intended feature; it is only exploitable because of the tx.origin check. |
| arbitrary-send-eth (High) | VulnerablePuzzle.solve() | False positive (by design) | The reward is meant to go to the solver. The real problem (front-running) is not detected by Slither. |
| arbitrary-send-eth (High) | FixedTreasury.emergencyWithdraw() | False positive | Protected by onlyRole(DEFAULT_ADMIN_ROLE). |
| arbitrary-send-eth (High) | FixedVoucherVault.claim() | False positive | Protected by an EIP-712 signature with nonce, deadline and domain. |
| erc20-interface (Medium) | VulnerableWallet, FixedWallet, IWallet | False positive | The wallets are not ERC20 tokens; the function is only named transfer(). Renaming it (e.g. sendEth) would remove the warning. |
| incorrect-equality (Medium) | FixedPuzzle.reveal() | False positive | Comparing two hashes with == is correct. The detector targets strict equality on balances. |
| missing-zero-check (Low) | 5 functions | Accepted risk | Sending to address(0) would only burn the caller's own funds; setOwner() is already part of Finding 2. |
| timestamp (Low) | FixedVoucherVault.claim() | Accepted risk | block.timestamp can be shifted by a few seconds; deadlines are in minutes or hours. |
| low-level-calls (Informational) | 12 functions | Accepted | call{value: ...}("") is the recommended way to send ETH (transfer() and send() are limited to 2300 gas). Every return value is checked. |
| missing-inheritance (Informational) | 6 contracts | False positive | Suggests inheriting the attackers' small interfaces; not relevant. |
| immutable-states (Optimization) | 7 variables | Improvement | owner variables could be immutable to save gas. No security impact. |

Fixed contracts only (`slither . --filter-paths "lib|test|script|vulnerable|attackers"`): 15 results, none of them a confirmed vulnerability (only the false positives and accepted risks listed above).

What Slither did NOT detect:
- Finding 2 (broken access control): setOwner() and setFee() without any check are not flagged.
- Finding 5 (front-running): transaction ordering is outside the scope of static analysis.
- Finding 4 is only flagged indirectly (arbitrary-send-eth); the missing nonce, deadline and domain are not detected.
- Finding 6 is reported as a reentrancy, not as a denial of service.

Conclusion: Slither found 2 vulnerabilities directly (reentrancy, tx.origin) and 2 indirectly, and produced several false positives. Static analysis is useful for fast triage, but only the exploit tests prove whether an issue is real and whether a fix works.

## 5. Tests, fuzzing and invariants

- Exploit tests: one or more per vulnerability, proving the attack works before the fix.
- Protection tests: the same attack reverts after the fix, and honest users can still use the contract.
- Fuzz tests (256 random inputs each): testFuzz_fixed_deposit_withdraw, testFuzz_fixed_random_caller_cannot_set_fee, testFuzz_fixed_refund_is_credited, testFuzz_fixed_voucher_used_only_once, testFuzz_fixed_stranger_cannot_use_alice_commit.
- Invariant tests (test/invariant, 256 runs x 500 random calls):
  - FixedVault: the contract balance always equals the sum of user balances (solvency).
  - FixedAuction: the contract balance always equals the highest bid plus all pending refunds, and the highest bid never decreases.

Run everything with `forge test`.

## 6. Residual risks and limits

- Every fix was validated on a local network only; the contracts are teaching examples, not production code, and were not reviewed by an external auditor.
- Single admin or owner keys (FixedTreasury, FixedWallet, FixedVoucherVault) remain single points of failure; a multisig or a timelock would reduce this risk.
- Cross-contract and read-only reentrancy, gas-exhaustion DoS (unbounded loops) and DEX sandwich attacks are not covered.
- Commit-reveal and pull payments improve security at the cost of extra transactions for users.
- Signed vouchers cannot be revoked before their deadline.
