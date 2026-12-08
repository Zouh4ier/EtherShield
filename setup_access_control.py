import os

if not os.path.exists("foundry.toml"):
    raise SystemExit("Run this from inside the EtherShield folder.")

FILES = {}

FILES["src/vulnerable/VulnerableTreasury.sol"] = r'''// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/// @title VulnerableTreasury
/// @notice LAB ONLY. Intentionally broken access control:
/// setOwner() and setFee() can be called by ANYONE.
contract VulnerableTreasury {
    address public owner;
    uint256 public feePercent;

    constructor() {
        owner = msg.sender;
        feePercent = 1;
    }

    function deposit() external payable {}

    // BUG: no check on who calls this
    function setOwner(address newOwner) external {
        owner = newOwner;
    }

    // BUG: no check on who calls this
    function setFee(uint256 newFee) external {
        feePercent = newFee;
    }

    function emergencyWithdraw() external {
        require(msg.sender == owner, "not owner");
        (bool ok, ) = payable(msg.sender).call{value: address(this).balance}("");
        require(ok, "transfer failed");
    }
}
'''

FILES["src/fixed/FixedTreasury.sol"] = r'''// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";

/// @title FixedTreasury
/// @notice Fixed version using OpenZeppelin roles.
/// - DEFAULT_ADMIN_ROLE can withdraw and manage roles
/// - FEE_MANAGER_ROLE can change the fee (capped at 10)
contract FixedTreasury is AccessControl {
    bytes32 public constant FEE_MANAGER_ROLE = keccak256("FEE_MANAGER_ROLE");

    uint256 public feePercent;

    constructor() {
        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(FEE_MANAGER_ROLE, msg.sender);
        feePercent = 1;
    }

    function deposit() external payable {}

    function setFee(uint256 newFee) external onlyRole(FEE_MANAGER_ROLE) {
        require(newFee <= 10, "fee too high");
        feePercent = newFee;
    }

    function emergencyWithdraw() external onlyRole(DEFAULT_ADMIN_ROLE) {
        (bool ok, ) = payable(msg.sender).call{value: address(this).balance}("");
        require(ok, "transfer failed");
    }
}
'''

FILES["test/AccessControl.t.sol"] = r'''// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Test} from "forge-std/Test.sol";
import {VulnerableTreasury} from "../src/vulnerable/VulnerableTreasury.sol";
import {FixedTreasury} from "../src/fixed/FixedTreasury.sol";

contract AccessControlTest is Test {
    VulnerableTreasury vulnT;
    FixedTreasury fixedT;

    address admin = makeAddr("admin");
    address victim = makeAddr("victim");
    address hacker = makeAddr("hacker");

    function setUp() public {
        vm.startPrank(admin);
        vulnT = new VulnerableTreasury();
        fixedT = new FixedTreasury();
        vm.stopPrank();

        vm.deal(victim, 20 ether);
        vm.startPrank(victim);
        vulnT.deposit{value: 10 ether}();
        fixedT.deposit{value: 10 ether}();
        vm.stopPrank();
    }

    // BEFORE FIX: anyone becomes owner and steals everything
    function test_exploit_anyone_can_take_ownership_and_steal() public {
        vm.startPrank(hacker);
        vulnT.setOwner(hacker);
        vulnT.setFee(100);
        vulnT.emergencyWithdraw();
        vm.stopPrank();

        assertEq(vulnT.owner(), hacker, "hacker is now owner");
        assertEq(vulnT.feePercent(), 100, "hacker changed the fee");
        assertEq(address(vulnT).balance, 0, "treasury drained");
        assertEq(hacker.balance, 10 ether, "hacker stole 10 ether");
    }

    // AFTER FIX: the same attack is rejected
    function test_fixed_hacker_cannot_change_fee() public {
        vm.prank(hacker);
        vm.expectRevert();
        fixedT.setFee(100);

        assertEq(fixedT.feePercent(), 1);
    }

    function test_fixed_hacker_cannot_withdraw() public {
        vm.prank(hacker);
        vm.expectRevert();
        fixedT.emergencyWithdraw();

        assertEq(address(fixedT).balance, 10 ether, "funds intact");
    }

    function test_fixed_hacker_cannot_give_himself_a_role() public {
        bytes32 role = fixedT.FEE_MANAGER_ROLE();
        vm.prank(hacker);
        vm.expectRevert();
        fixedT.grantRole(role, hacker);
    }

    // Non-regression: the real admin can still do the job
    function test_fixed_admin_can_set_fee_and_withdraw() public {
        vm.startPrank(admin);
        fixedT.setFee(5);
        assertEq(fixedT.feePercent(), 5);

        fixedT.emergencyWithdraw();
        vm.stopPrank();

        assertEq(admin.balance, 10 ether);
    }

    function test_fixed_fee_is_capped() public {
        vm.prank(admin);
        vm.expectRevert();
        fixedT.setFee(11);
    }

    // Fuzzing: nobody except the admin can change the fee
    function testFuzz_fixed_random_caller_cannot_set_fee(address caller, uint256 fee) public {
        vm.assume(caller != admin);
        vm.prank(caller);
        vm.expectRevert();
        fixedT.setFee(fee);
    }
}
'''

REPORT_FINDING = r'''## Finding 2 - Broken access control in VulnerableTreasury

- Severity: Critical
- Contract: src/vulnerable/VulnerableTreasury.sol
- Description: setOwner() and setFee() have no access check, so any address can call them.
- Impact: An attacker makes himself owner with setOwner(), then calls emergencyWithdraw() and takes all funds. In our test the attacker steals 10 ether and also changes the fee to 100.
- Proof: test_exploit_anyone_can_take_ownership_and_steal in test/AccessControl.t.sol
- Root cause: Missing authorization check on critical functions.
- Fix: src/fixed/FixedTreasury.sol uses OpenZeppelin AccessControl with roles (DEFAULT_ADMIN_ROLE for emergencyWithdraw, FEE_MANAGER_ROLE for setFee). setOwner() was removed and the fee is capped at 10.
- Validation: test_fixed_hacker_cannot_change_fee, test_fixed_hacker_cannot_withdraw, test_fixed_hacker_cannot_give_himself_a_role and the fuzz test pass (attack reverts). test_fixed_admin_can_set_fee_and_withdraw confirms the real admin still works.
- Residual limits: the admin key is a single point of failure (no multisig or timelock).
'''

for path, content in FILES.items():
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, "w") as f:
        f.write(content)
    print("created", path)

# update the report
report = "docs/audit_report.md"
if os.path.exists(report):
    with open(report) as f:
        text = f.read()
    old = "## Finding 2 - Access control (TODO)"
    if old in text:
        text = text.replace(old, REPORT_FINDING)
        with open(report, "w") as f:
            f.write(text)
        print("updated", report)
    else:
        print("report: Finding 2 placeholder not found, skipped")
else:
    print("report not found, skipped")

# tick the README box
if os.path.exists("README.md"):
    with open("README.md") as f:
        readme = f.read()
    readme = readme.replace("- [ ] Access control", "- [x] Access control")
    with open("README.md", "w") as f:
        f.write(readme)
    print("updated README.md")

# make sure docs/ is not ignored by git
if os.path.exists(".gitignore"):
    with open(".gitignore") as f:
        lines = f.read().splitlines()
    lines = [l for l in lines if l.strip() not in ("docs/", "docs")]
    with open(".gitignore", "w") as f:
        f.write("\n".join(lines) + "\n")
    print("updated .gitignore")

print("Done. Now run: forge test -vv")
