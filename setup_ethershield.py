import os

if not os.path.exists("foundry.toml"):
    raise SystemExit("Run this from inside the EtherShield folder (after forge init).")

FILES = {}

FILES["remappings.txt"] = r'''@openzeppelin/=lib/openzeppelin-contracts/
forge-std/=lib/forge-std/src/
'''

FILES["src/vulnerable/VulnerableVault.sol"] = r'''// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title VulnerableVault
/// @notice LAB ONLY. Intentionally vulnerable to reentrancy.
/// The balance is set to 0 AFTER the external call (breaks Checks-Effects-Interactions).
contract VulnerableVault {
    mapping(address => uint256) public balances;

    function deposit() external payable {
        balances[msg.sender] += msg.value;
    }

    function withdraw() external {
        uint256 amount = balances[msg.sender];
        require(amount > 0, "no balance");

        // INTERACTION before EFFECT -> reentrancy
        (bool ok, ) = msg.sender.call{value: amount}("");
        require(ok, "transfer failed");

        balances[msg.sender] = 0;
    }

    function totalBalance() external view returns (uint256) {
        return address(this).balance;
    }
}
'''

FILES["src/fixed/FixedVault.sol"] = r'''// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {ReentrancyGuard} from "@openzeppelin/contracts/utils/ReentrancyGuard.sol";

/// @title FixedVault
/// @notice Fixed version: Checks-Effects-Interactions + ReentrancyGuard.
contract FixedVault is ReentrancyGuard {
    mapping(address => uint256) public balances;

    function deposit() external payable {
        balances[msg.sender] += msg.value;
    }

    function withdraw() external nonReentrant {
        // CHECK
        uint256 amount = balances[msg.sender];
        require(amount > 0, "no balance");

        // EFFECT
        balances[msg.sender] = 0;

        // INTERACTION
        (bool ok, ) = msg.sender.call{value: amount}("");
        require(ok, "transfer failed");
    }

    function totalBalance() external view returns (uint256) {
        return address(this).balance;
    }
}
'''

FILES["src/attackers/ReentrancyAttacker.sol"] = r'''// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IVault {
    function deposit() external payable;
    function withdraw() external;
}

/// @notice LAB ONLY. Attacker contract used against our own local vault.
contract ReentrancyAttacker {
    IVault public immutable vault;

    constructor(address _vault) {
        vault = IVault(_vault);
    }

    function attack() external payable {
        require(msg.value >= 1 ether, "need 1 ether");
        vault.deposit{value: msg.value}();
        vault.withdraw();
    }

    receive() external payable {
        if (address(vault).balance >= 1 ether) {
            vault.withdraw();
        }
    }
}
'''

FILES["test/Reentrancy.t.sol"] = r'''// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {VulnerableVault} from "../src/vulnerable/VulnerableVault.sol";
import {FixedVault} from "../src/fixed/FixedVault.sol";
import {ReentrancyAttacker} from "../src/attackers/ReentrancyAttacker.sol";

contract ReentrancyTest is Test {
    VulnerableVault vulnVault;
    FixedVault fixedVault;

    address victim = makeAddr("victim");
    address hacker = makeAddr("hacker");

    function setUp() public {
        vulnVault = new VulnerableVault();
        fixedVault = new FixedVault();

        vm.deal(victim, 20 ether);
        vm.deal(hacker, 2 ether);

        vm.startPrank(victim);
        vulnVault.deposit{value: 10 ether}();
        fixedVault.deposit{value: 10 ether}();
        vm.stopPrank();
    }

    // BEFORE FIX: attacker deposits 1 ether and drains everything
    function test_exploit_drains_vulnerable_vault() public {
        vm.startPrank(hacker);
        ReentrancyAttacker attacker = new ReentrancyAttacker(address(vulnVault));
        attacker.attack{value: 1 ether}();
        vm.stopPrank();

        assertEq(address(vulnVault).balance, 0, "vault should be drained");
        assertEq(address(attacker).balance, 11 ether, "attacker stole victim funds");
    }

    // AFTER FIX: same attack fails and victim funds are safe
    function test_fixed_vault_blocks_attack() public {
        vm.startPrank(hacker);
        ReentrancyAttacker attacker = new ReentrancyAttacker(address(fixedVault));
        vm.expectRevert();
        attacker.attack{value: 1 ether}();
        vm.stopPrank();

        assertEq(address(fixedVault).balance, 10 ether, "victim funds intact");
    }

    // Non-regression: honest users can still deposit and withdraw
    function test_fixed_vault_honest_withdraw() public {
        uint256 before = victim.balance;
        vm.prank(victim);
        fixedVault.withdraw();
        assertEq(victim.balance, before + 10 ether);
        assertEq(fixedVault.balances(victim), 0);
    }

    // Fuzzing: any amount deposited can be fully withdrawn
    function testFuzz_fixed_deposit_withdraw(uint96 rawAmount) public {
        uint256 amount = bound(uint256(rawAmount), 1, 100 ether);
        address user = makeAddr("fuzzUser");
        vm.deal(user, amount);

        vm.startPrank(user);
        fixedVault.deposit{value: amount}();
        fixedVault.withdraw();
        vm.stopPrank();

        assertEq(user.balance, amount);
    }
}
'''

FILES["docs/audit_report.md"] = r'''# EtherShield - Audit Report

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
'''

FILES["README.md"] = r'''# EtherShield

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
'''

for default in ["src/Counter.sol", "test/Counter.t.sol", "script/Counter.s.sol"]:
    if os.path.exists(default):
        os.remove(default)

for path, content in FILES.items():
    folder = os.path.dirname(path)
    if folder:
        os.makedirs(folder, exist_ok=True)
    with open(path, "w") as f:
        f.write(content)
    print("created", path)

print("Done. Now run: forge test -vv")
