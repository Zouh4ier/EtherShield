# EtherShield

Ethereum smart contract security lab: six classic vulnerabilities, each with an intentionally
vulnerable contract, an exploit test, a fixed contract and tests proving the fix.
Local network only (Anvil), fake funds, Anvil test keys only.

## Vulnerabilities covered

| # | Vulnerability | Vulnerable contract | Fixed contract | Tests |
|---|---------------|---------------------|----------------|-------|
| 1 | Reentrancy | VulnerableVault | FixedVault (CEI + ReentrancyGuard) | test/Reentrancy.t.sol |
| 2 | Access control | VulnerableTreasury | FixedTreasury (OpenZeppelin AccessControl) | test/AccessControl.t.sol |
| 3 | tx.origin | VulnerableWallet | FixedWallet (msg.sender) | test/TxOrigin.t.sol |
| 4 | Signature replay | VulnerableVoucherVault | FixedVoucherVault (EIP-712, nonce, deadline) | test/SignatureReplay.t.sol |
| 5 | Front-running / MEV | VulnerablePuzzle | FixedPuzzle (commit-reveal) | test/FrontRunning.t.sol |
| 6 | Denial of service | VulnerableAuction | FixedAuction (pull payments) | test/DoS.t.sol |

## Project structure

    src/vulnerable/     intentionally vulnerable contracts (LAB ONLY)
    src/fixed/          corrected contracts
    src/attackers/      attacker contracts used in the exploits
    test/               Forge tests: exploit before fix, protection after fix, fuzz tests
    test/invariant/     invariant tests on the fixed contracts
    script/Deploy.s.sol deploys and funds every contract on a local Anvil node
    docs/audit_report.md   audit report (findings, Slither classification, limits)
    docs/slither_report.md raw Slither output
    docs/DEMO.md           step-by-step live demo on Anvil

## Requirements (Ubuntu)

    sudo apt install -y git curl build-essential pipx
    curl -L https://foundry.paradigm.xyz | bash
    foundryup
    pipx install slither-analyzer

## Install

    git clone --recurse-submodules git@github.com:Zouh4ier/EtherShield.git
    cd EtherShield
    forge build

## Run the tests

    forge test                                      # everything
    forge test --match-contract TxOriginTest -vv    # one lab
    forge test --match-test test_exploit_drains_vulnerable_vault -vvvv   # full call trace
    forge test --match-path "test/invariant/*" -vv  # invariant tests

## Deploy on a local Anvil node

    anvil            # terminal 1

    # terminal 2
    forge script script/Deploy.s.sol --rpc-url http://127.0.0.1:8545 --private-key <ANVIL_ACCOUNT_0_KEY> --broadcast

The script refuses to run on any chain other than Anvil (chain id 31337).
See docs/DEMO.md for live attacks with `cast`.

## Static analysis

    slither . --filter-paths "lib|test|script"

## Security rules

Only use the fake test keys printed by Anvil. Never use a real private key, never deploy these
contracts on a public network, and never test contracts you do not own.

## Status

- [x] Reentrancy
- [x] Access control
- [x] tx.origin
- [x] Signature replay
- [x] Front-running / MEV
- [x] Denial of service
- [x] Deployment script and live demo
- [x] Fuzzing and invariant tests
- [x] Slither audit
- [x] Final audit report
