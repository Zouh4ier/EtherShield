# EtherShield

Ethereum smart contract security lab (local network only, fake funds).

## Structure

- src/vulnerable : intentionally vulnerable contracts
- src/fixed : corrected contracts
- src/attackers : attacker contracts used in the lab
- test : Forge tests (exploit before fix, protection after fix)
- docs/audit_report.md : audit report

## Run

    forge build
    forge test -vv

## Run on local Anvil

    anvil

In another terminal:

    forge create src/vulnerable/VulnerableVault.sol:VulnerableVault --rpc-url http://127.0.0.1:8545 --private-key <ANVIL_TEST_KEY> --broadcast

Only use the fake test keys printed by Anvil. Never use a real private key.

## Status

- [x] Reentrancy
- [ ] Access control
- [ ] tx.origin
- [ ] Signature replay
- [ ] Front-running / MEV
- [ ] Denial of service
