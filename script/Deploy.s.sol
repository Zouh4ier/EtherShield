// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import {Script, console} from "forge-std/Script.sol";

import {VulnerableVault} from "../src/vulnerable/VulnerableVault.sol";
import {FixedVault} from "../src/fixed/FixedVault.sol";
import {VulnerableTreasury} from "../src/vulnerable/VulnerableTreasury.sol";
import {FixedTreasury} from "../src/fixed/FixedTreasury.sol";
import {VulnerableWallet} from "../src/vulnerable/VulnerableWallet.sol";
import {FixedWallet} from "../src/fixed/FixedWallet.sol";
import {VulnerableVoucherVault} from "../src/vulnerable/VulnerableVoucherVault.sol";
import {FixedVoucherVault} from "../src/fixed/FixedVoucherVault.sol";
import {VulnerablePuzzle} from "../src/vulnerable/VulnerablePuzzle.sol";
import {FixedPuzzle} from "../src/fixed/FixedPuzzle.sol";
import {VulnerableAuction} from "../src/vulnerable/VulnerableAuction.sol";
import {FixedAuction} from "../src/fixed/FixedAuction.sol";

/// @notice Deploys every lab contract (vulnerable + fixed) on a LOCAL Anvil node,
/// and funds them with fake ETH so attacks can be demonstrated live.
///
/// Usage (Anvil running in another terminal):
///   forge script script/Deploy.s.sol --rpc-url http://127.0.0.1:8545 \
///       --private-key <ANVIL_ACCOUNT_0_KEY> --broadcast
contract Deploy is Script {
    function run() external {
        require(block.chainid == 31337, "LOCAL ANVIL ONLY (chain id 31337)");

        bytes32 puzzleAnswerHash = keccak256(abi.encodePacked("ethershield"));

        vm.startBroadcast();

        // 1. Reentrancy
        VulnerableVault vulnVault = new VulnerableVault();
        FixedVault fixedVault = new FixedVault();
        vulnVault.deposit{value: 10 ether}();
        fixedVault.deposit{value: 10 ether}();

        // 2. Access control
        VulnerableTreasury vulnTreasury = new VulnerableTreasury();
        FixedTreasury fixedTreasury = new FixedTreasury();
        vulnTreasury.deposit{value: 10 ether}();
        fixedTreasury.deposit{value: 10 ether}();

        // 3. tx.origin
        VulnerableWallet vulnWallet = new VulnerableWallet{value: 10 ether}();
        FixedWallet fixedWallet = new FixedWallet{value: 10 ether}();

        // 4. Signature replay
        VulnerableVoucherVault vulnVoucher = new VulnerableVoucherVault{value: 10 ether}();
        FixedVoucherVault fixedVoucher = new FixedVoucherVault{value: 10 ether}();

        // 5. Front-running (answer: "ethershield")
        VulnerablePuzzle vulnPuzzle = new VulnerablePuzzle{value: 10 ether}(puzzleAnswerHash);
        FixedPuzzle fixedPuzzle = new FixedPuzzle{value: 10 ether}(puzzleAnswerHash);

        // 6. Denial of service
        VulnerableAuction vulnAuction = new VulnerableAuction();
        FixedAuction fixedAuction = new FixedAuction();

        vm.stopBroadcast();

        console.log("=== EtherShield lab deployed on Anvil ===");
        console.log("VulnerableVault        ", address(vulnVault));
        console.log("FixedVault             ", address(fixedVault));
        console.log("VulnerableTreasury     ", address(vulnTreasury));
        console.log("FixedTreasury          ", address(fixedTreasury));
        console.log("VulnerableWallet       ", address(vulnWallet));
        console.log("FixedWallet            ", address(fixedWallet));
        console.log("VulnerableVoucherVault ", address(vulnVoucher));
        console.log("FixedVoucherVault      ", address(fixedVoucher));
        console.log("VulnerablePuzzle       ", address(vulnPuzzle));
        console.log("FixedPuzzle            ", address(fixedPuzzle));
        console.log("VulnerableAuction      ", address(vulnAuction));
        console.log("FixedAuction           ", address(fixedAuction));
    }
}
