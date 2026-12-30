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

## Finding 3 - tx.origin authentication in VulnerableWallet

- Severity: High
- Contract: src/vulnerable/VulnerableWallet.sol
- Description: transfer() checks `tx.origin == owner`. tx.origin is the account that started the transaction, not the direct caller. If the owner is tricked into calling a malicious contract, that contract can call transfer() and the check still passes.
- Impact: Phishing. A malicious contract (TxOriginAttacker, "claimReward") drains the whole wallet as soon as the owner interacts with it. In our test the hacker steals 10 ether.
- Proof: test_exploit_phishing_drains_vulnerable_wallet in test/TxOrigin.t.sol
- Root cause: Using tx.origin for authorization instead of msg.sender.
- Fix: src/fixed/FixedWallet.sol checks `msg.sender == owner`. When the call passes through the attacker contract, msg.sender is the attacker, so the call reverts with "not owner".
- Validation: test_fixed_wallet_blocks_phishing passes (attack reverts, funds stay in the wallet). test_fixed_owner_can_still_transfer confirms the real owner can still send funds.
- Residual limits: the owner can still be tricked into signing a direct transfer to the attacker (social engineering); a single owner key remains a single point of failure.

## Finding 4 - Signature replay in VulnerableVoucherVault.claim()

- Severity: Critical
- Contract: src/vulnerable/VulnerableVoucherVault.sol
- Description: claim() accepts a voucher signed by the owner over (to, amount) only. The signed message has no nonce, no expiry and no domain separation, so a valid signature stays valid forever and on any contract that uses the same format.
- Impact: (1) Same-contract replay: a 1 ether voucher is reused 10 times and drains the whole 10 ether vault. (2) Cross-contract replay: the same voucher also pays on a second vault owned by the same signer.
- Proof: test_exploit_replay_same_signature_drains_vault and test_exploit_cross_contract_replay in test/SignatureReplay.t.sol
- Root cause: The signature does not bind the message to a single use (nonce), a time window (deadline) or a specific contract and chain (domain).
- Fix: src/fixed/FixedVoucherVault.sol uses OpenZeppelin EIP712 typed data: Claim(to, amount, nonce, deadline). The domain includes name, version, chainId and the contract address. The nonce is incremented before the ETH transfer, and expired vouchers are rejected. OpenZeppelin ECDSA also rejects malleable signatures.
- Validation: test_fixed_replay_is_blocked, test_fixed_expired_signature_is_rejected and test_fixed_cross_contract_replay_is_blocked pass (all revert). test_fixed_honest_claim_works confirms normal use. testFuzz_fixed_voucher_used_only_once checks 256 random amounts.
- Residual limits: the owner cannot cancel a voucher before its deadline (no revoke function); if the owner's private key is stolen, the attacker can sign any voucher; a pending claim transaction can still be front-run, but the funds always go to the signed "to" address.

## Finding 5 - Front-running in VulnerablePuzzle.solve()

- Severity: High
- Contract: src/vulnerable/VulnerablePuzzle.sol
- Description: solve() pays the reward to the first caller who sends the correct answer, and the answer is sent in clear text. Pending transactions are public in the mempool, so anyone can copy the answer and submit it with a higher gas price to be executed first.
- Impact: The person who solved the puzzle loses the reward to a bot. In our test the bot takes the 10 ether reward and Alice's transaction reverts with "already solved". This is a form of MEV (value extracted by reordering transactions).
- Proof: test_exploit_bot_steals_reward_by_copying_answer in test/FrontRunning.t.sol
- Root cause: A secret that gives a reward is published in a pending transaction, and the outcome depends only on transaction order.
- Fix: src/fixed/FixedPuzzle.sol uses commit-reveal. The player first commits keccak256(player, answer, salt), then reveals the answer and the salt at least one block later. The player's address in the commitment makes a copied commit or reveal useless, the salt prevents guessing the answer from the commitment, and the one-block delay prevents a late commit from being revealed before the honest player.
- Validation: test_fixed_bot_copying_reveal_fails ("no commit"), test_fixed_bot_copying_commit_fails ("commit mismatch"), test_fixed_bot_late_commit_cannot_jump_ahead and test_fixed_reveal_in_same_block_is_rejected ("reveal too early") pass. test_fixed_honest_commit_reveal_works confirms normal use, and testFuzz_fixed_stranger_cannot_use_alice_commit checks 256 random attacker addresses.
- Residual limits: two transactions are needed (more gas, worse UX); a block producer could still censor or delay a reveal; other MEV attacks such as sandwich attacks on DEX swaps need different defences (slippage limits, deadlines, private transaction relays).

## Finding 6 - Denial of Service in VulnerableAuction.bid()

- Severity: High
- Contract: src/vulnerable/VulnerableAuction.sol
- Description: bid() refunds the previous highest bidder with an external call and requires it to succeed. If the previous bidder is a contract that rejects ETH, every new bid reverts.
- Impact: The auction is blocked forever. The attacker (DoSAttacker) wins with a low bid of 2 ether while honest users offering 5 ether are rejected. No funds are stolen, but the contract becomes unusable.
- Proof: test_exploit_attacker_blocks_auction in test/DoS.t.sol
- Root cause: "Push" payment: a critical operation depends on the success of an external call to an address controlled by a user.
- Fix: src/fixed/FixedAuction.sol uses the pull-payment pattern. bid() only records the amount owed in pendingReturns; each user withdraws their own funds with withdraw(), which follows Checks-Effects-Interactions.
- Validation: test_fixed_auction_keeps_working passes (bob outbids the attacker), test_fixed_outbid_user_can_withdraw confirms refunds work and cannot be claimed twice, testFuzz_fixed_refund_is_credited checks 256 random bid pairs.
- Residual limits: users must call withdraw() themselves (worse UX); the auction has no end time or winner payout in this lab version; DoS by gas exhaustion (unbounded loops) is not covered.

## Slither results (TODO)
