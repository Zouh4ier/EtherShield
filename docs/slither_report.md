'forge clean' running (wd: /home/user/EtherShield)
'forge config --json' running
'forge build --build-info --deny never --skip ./test/** ./script/** --force' running (wd: /home/user/EtherShield)
**THIS CHECKLIST IS NOT COMPLETE**. Use `--show-ignored-findings` to show all the results.
Summary
 - [arbitrary-send-eth](#arbitrary-send-eth) (5 results) (High)
 - [reentrancy-eth](#reentrancy-eth) (2 results) (High)
 - [erc20-interface](#erc20-interface) (3 results) (Medium)
 - [incorrect-equality](#incorrect-equality) (1 results) (Medium)
 - [tx-origin](#tx-origin) (1 results) (Medium)
 - [missing-zero-check](#missing-zero-check) (5 results) (Low)
 - [timestamp](#timestamp) (1 results) (Low)
 - [low-level-calls](#low-level-calls) (12 results) (Informational)
 - [missing-inheritance](#missing-inheritance) (6 results) (Informational)
 - [immutable-states](#immutable-states) (7 results) (Optimization)
## arbitrary-send-eth
Impact: High
Confidence: Medium
 - [ ] ID-0
[VulnerablePuzzle.solve(string)](src/vulnerable/VulnerablePuzzle.sol#L16-L26) sends eth to arbitrary user
	Dangerous calls:
	- [(ok,None) = address(msg.sender).call{value: address(this).balance}()](src/vulnerable/VulnerablePuzzle.sol#L24)

src/vulnerable/VulnerablePuzzle.sol#L16-L26


 - [ ] ID-1
[FixedTreasury.emergencyWithdraw()](src/fixed/FixedTreasury.sol#L28-L31) sends eth to arbitrary user
	Dangerous calls:
	- [(ok,None) = address(msg.sender).call{value: address(this).balance}()](src/fixed/FixedTreasury.sol#L29)

src/fixed/FixedTreasury.sol#L28-L31


 - [ ] ID-2
[VulnerableWallet.transfer(address,uint256)](src/vulnerable/VulnerableWallet.sol#L15-L21) sends eth to arbitrary user
	Dangerous calls:
	- [(ok,None) = to.call{value: amount}()](src/vulnerable/VulnerableWallet.sol#L19)

src/vulnerable/VulnerableWallet.sol#L15-L21


 - [ ] ID-3
[VulnerableVoucherVault.claim(address,uint256,bytes)](src/vulnerable/VulnerableVoucherVault.sol#L19-L31) sends eth to arbitrary user
	Dangerous calls:
	- [(ok,None) = address(to).call{value: amount}()](src/vulnerable/VulnerableVoucherVault.sol#L29)

src/vulnerable/VulnerableVoucherVault.sol#L19-L31


 - [ ] ID-4
[FixedVoucherVault.claim(address,uint256,uint256,bytes)](src/fixed/FixedVoucherVault.sol#L24-L38) sends eth to arbitrary user
	Dangerous calls:
	- [(ok,None) = address(to).call{value: amount}()](src/fixed/FixedVoucherVault.sol#L36)

src/fixed/FixedVoucherVault.sol#L24-L38


## reentrancy-eth
Impact: High
Confidence: Medium
 - [ ] ID-5
Reentrancy in [VulnerableVault.withdraw()](src/vulnerable/VulnerableVault.sol#L14-L23):
	External calls:
	- [(ok,None) = msg.sender.call{value: amount}()](src/vulnerable/VulnerableVault.sol#L19)
	State variables written after the call(s):
	- [balances[msg.sender] = 0](src/vulnerable/VulnerableVault.sol#L22)
	[VulnerableVault.balances](src/vulnerable/VulnerableVault.sol#L8) can be used in cross function reentrancies:
	- [VulnerableVault.balances](src/vulnerable/VulnerableVault.sol#L8)
	- [VulnerableVault.deposit()](src/vulnerable/VulnerableVault.sol#L10-L12)
	- [VulnerableVault.withdraw()](src/vulnerable/VulnerableVault.sol#L14-L23)

src/vulnerable/VulnerableVault.sol#L14-L23


 - [ ] ID-6
Reentrancy in [VulnerableAuction.bid()](src/vulnerable/VulnerableAuction.sol#L11-L24):
	External calls:
	- [(ok,None) = highestBidder.call{value: highestBid}()](src/vulnerable/VulnerableAuction.sol#L18)
	State variables written after the call(s):
	- [highestBid = msg.value](src/vulnerable/VulnerableAuction.sol#L23)
	[VulnerableAuction.highestBid](src/vulnerable/VulnerableAuction.sol#L9) can be used in cross function reentrancies:
	- [VulnerableAuction.bid()](src/vulnerable/VulnerableAuction.sol#L11-L24)
	- [VulnerableAuction.highestBid](src/vulnerable/VulnerableAuction.sol#L9)
	- [highestBidder = msg.sender](src/vulnerable/VulnerableAuction.sol#L22)
	[VulnerableAuction.highestBidder](src/vulnerable/VulnerableAuction.sol#L8) can be used in cross function reentrancies:
	- [VulnerableAuction.bid()](src/vulnerable/VulnerableAuction.sol#L11-L24)
	- [VulnerableAuction.highestBidder](src/vulnerable/VulnerableAuction.sol#L8)

src/vulnerable/VulnerableAuction.sol#L11-L24


## erc20-interface
Impact: Medium
Confidence: High
 - [ ] ID-7
[IWallet](src/attackers/TxOriginAttacker.sol#L4-L6) has incorrect ERC20 function interface:[IWallet.transfer(address,uint256)](src/attackers/TxOriginAttacker.sol#L5)

src/attackers/TxOriginAttacker.sol#L4-L6


 - [ ] ID-8
[VulnerableWallet](src/vulnerable/VulnerableWallet.sol#L6-L22) has incorrect ERC20 function interface:[VulnerableWallet.transfer(address,uint256)](src/vulnerable/VulnerableWallet.sol#L15-L21)

src/vulnerable/VulnerableWallet.sol#L6-L22


 - [ ] ID-9
[FixedWallet](src/fixed/FixedWallet.sol#L6-L22) has incorrect ERC20 function interface:[FixedWallet.transfer(address,uint256)](src/fixed/FixedWallet.sol#L15-L21)

src/fixed/FixedWallet.sol#L6-L22


## incorrect-equality
Impact: Medium
Confidence: High
 - [ ] ID-10
[FixedPuzzle.reveal(string,bytes32)](src/fixed/FixedPuzzle.sol#L31-L45) uses a dangerous strict equality:
	- [require(bool,string)(computeCommitment(msg.sender,answer,salt) == c.hash,commit mismatch)](src/fixed/FixedPuzzle.sol#L39)

src/fixed/FixedPuzzle.sol#L31-L45


## tx-origin
Impact: Medium
Confidence: Medium
 - [ ] ID-11
[VulnerableWallet.transfer(address,uint256)](src/vulnerable/VulnerableWallet.sol#L15-L21) uses tx.origin for authorization: [require(bool,string)(tx.origin == owner,not owner)](src/vulnerable/VulnerableWallet.sol#L18)

src/vulnerable/VulnerableWallet.sol#L15-L21


## missing-zero-check
Impact: Low
Confidence: Medium
 - [ ] ID-12
[FixedWallet.transfer(address,uint256).to](src/fixed/FixedWallet.sol#L15) lacks a zero-check on :
		- [(ok,None) = to.call{value: amount}()](src/fixed/FixedWallet.sol#L19)

src/fixed/FixedWallet.sol#L15


 - [ ] ID-13
[VulnerableTreasury.setOwner(address).newOwner](src/vulnerable/VulnerableTreasury.sol#L19) lacks a zero-check on :
		- [owner = newOwner](src/vulnerable/VulnerableTreasury.sol#L20)

src/vulnerable/VulnerableTreasury.sol#L19


 - [ ] ID-14
[VulnerableWallet.transfer(address,uint256).to](src/vulnerable/VulnerableWallet.sol#L15) lacks a zero-check on :
		- [(ok,None) = to.call{value: amount}()](src/vulnerable/VulnerableWallet.sol#L19)

src/vulnerable/VulnerableWallet.sol#L15


 - [ ] ID-15
[FixedVoucherVault.claim(address,uint256,uint256,bytes).to](src/fixed/FixedVoucherVault.sol#L24) lacks a zero-check on :
		- [(ok,None) = address(to).call{value: amount}()](src/fixed/FixedVoucherVault.sol#L36)

src/fixed/FixedVoucherVault.sol#L24


 - [ ] ID-16
[VulnerableVoucherVault.claim(address,uint256,bytes).to](src/vulnerable/VulnerableVoucherVault.sol#L19) lacks a zero-check on :
		- [(ok,None) = address(to).call{value: amount}()](src/vulnerable/VulnerableVoucherVault.sol#L29)

src/vulnerable/VulnerableVoucherVault.sol#L19


## timestamp
Impact: Low
Confidence: Medium
 - [ ] ID-17
[FixedVoucherVault.claim(address,uint256,uint256,bytes)](src/fixed/FixedVoucherVault.sol#L24-L38) uses timestamp for comparisons
	Dangerous comparisons:
	- [require(bool,string)(block.timestamp <= deadline,expired)](src/fixed/FixedVoucherVault.sol#L26)

src/fixed/FixedVoucherVault.sol#L24-L38


## low-level-calls
Impact: Informational
Confidence: High
 - [ ] ID-18
Low level call in [VulnerableVault.withdraw()](src/vulnerable/VulnerableVault.sol#L14-L23):
	- [(ok,None) = msg.sender.call{value: amount}()](src/vulnerable/VulnerableVault.sol#L19)

src/vulnerable/VulnerableVault.sol#L14-L23


 - [ ] ID-19
Low level call in [FixedAuction.withdraw()](src/fixed/FixedAuction.sol#L26-L35):
	- [(ok,None) = msg.sender.call{value: amount}()](src/fixed/FixedAuction.sol#L33)

src/fixed/FixedAuction.sol#L26-L35


 - [ ] ID-20
Low level call in [FixedVoucherVault.claim(address,uint256,uint256,bytes)](src/fixed/FixedVoucherVault.sol#L24-L38):
	- [(ok,None) = address(to).call{value: amount}()](src/fixed/FixedVoucherVault.sol#L36)

src/fixed/FixedVoucherVault.sol#L24-L38


 - [ ] ID-21
Low level call in [FixedTreasury.emergencyWithdraw()](src/fixed/FixedTreasury.sol#L28-L31):
	- [(ok,None) = address(msg.sender).call{value: address(this).balance}()](src/fixed/FixedTreasury.sol#L29)

src/fixed/FixedTreasury.sol#L28-L31


 - [ ] ID-22
Low level call in [VulnerableTreasury.emergencyWithdraw()](src/vulnerable/VulnerableTreasury.sol#L28-L32):
	- [(ok,None) = address(msg.sender).call{value: address(this).balance}()](src/vulnerable/VulnerableTreasury.sol#L30)

src/vulnerable/VulnerableTreasury.sol#L28-L32


 - [ ] ID-23
Low level call in [FixedWallet.transfer(address,uint256)](src/fixed/FixedWallet.sol#L15-L21):
	- [(ok,None) = to.call{value: amount}()](src/fixed/FixedWallet.sol#L19)

src/fixed/FixedWallet.sol#L15-L21


 - [ ] ID-24
Low level call in [FixedVault.withdraw()](src/fixed/FixedVault.sol#L15-L26):
	- [(ok,None) = msg.sender.call{value: amount}()](src/fixed/FixedVault.sol#L24)

src/fixed/FixedVault.sol#L15-L26


 - [ ] ID-25
Low level call in [VulnerableWallet.transfer(address,uint256)](src/vulnerable/VulnerableWallet.sol#L15-L21):
	- [(ok,None) = to.call{value: amount}()](src/vulnerable/VulnerableWallet.sol#L19)

src/vulnerable/VulnerableWallet.sol#L15-L21


 - [ ] ID-26
Low level call in [VulnerableVoucherVault.claim(address,uint256,bytes)](src/vulnerable/VulnerableVoucherVault.sol#L19-L31):
	- [(ok,None) = address(to).call{value: amount}()](src/vulnerable/VulnerableVoucherVault.sol#L29)

src/vulnerable/VulnerableVoucherVault.sol#L19-L31


 - [ ] ID-27
Low level call in [FixedPuzzle.reveal(string,bytes32)](src/fixed/FixedPuzzle.sol#L31-L45):
	- [(ok,None) = address(msg.sender).call{value: address(this).balance}()](src/fixed/FixedPuzzle.sol#L43)

src/fixed/FixedPuzzle.sol#L31-L45


 - [ ] ID-28
Low level call in [VulnerableAuction.bid()](src/vulnerable/VulnerableAuction.sol#L11-L24):
	- [(ok,None) = highestBidder.call{value: highestBid}()](src/vulnerable/VulnerableAuction.sol#L18)

src/vulnerable/VulnerableAuction.sol#L11-L24


 - [ ] ID-29
Low level call in [VulnerablePuzzle.solve(string)](src/vulnerable/VulnerablePuzzle.sol#L16-L26):
	- [(ok,None) = address(msg.sender).call{value: address(this).balance}()](src/vulnerable/VulnerablePuzzle.sol#L24)

src/vulnerable/VulnerablePuzzle.sol#L16-L26


## missing-inheritance
Impact: Informational
Confidence: High
 - [ ] ID-30
[FixedVault](src/fixed/FixedVault.sol#L8-L31) should inherit from [IVault](src/attackers/ReentrancyAttacker.sol#L4-L7)

src/fixed/FixedVault.sol#L8-L31


 - [ ] ID-31
[VulnerableAuction](src/vulnerable/VulnerableAuction.sol#L7-L25) should inherit from [IAuction](src/attackers/DoSAttacker.sol#L4-L6)

src/vulnerable/VulnerableAuction.sol#L7-L25


 - [ ] ID-32
[VulnerableWallet](src/vulnerable/VulnerableWallet.sol#L6-L22) should inherit from [IWallet](src/attackers/TxOriginAttacker.sol#L4-L6)

src/vulnerable/VulnerableWallet.sol#L6-L22


 - [ ] ID-33
[VulnerableVault](src/vulnerable/VulnerableVault.sol#L7-L28) should inherit from [IVault](src/attackers/ReentrancyAttacker.sol#L4-L7)

src/vulnerable/VulnerableVault.sol#L7-L28


 - [ ] ID-34
[FixedAuction](src/fixed/FixedAuction.sol#L7-L36) should inherit from [IAuction](src/attackers/DoSAttacker.sol#L4-L6)

src/fixed/FixedAuction.sol#L7-L36


 - [ ] ID-35
[FixedWallet](src/fixed/FixedWallet.sol#L6-L22) should inherit from [IWallet](src/attackers/TxOriginAttacker.sol#L4-L6)

src/fixed/FixedWallet.sol#L6-L22


## immutable-states
Impact: Optimization
Confidence: High
 - [ ] ID-36
[TxOriginAttacker.wallet](src/attackers/TxOriginAttacker.sol#L10) should be immutable 

src/attackers/TxOriginAttacker.sol#L10


 - [ ] ID-37
[FixedWallet.owner](src/fixed/FixedWallet.sol#L7) should be immutable 

src/fixed/FixedWallet.sol#L7


 - [ ] ID-38
[VulnerableWallet.owner](src/vulnerable/VulnerableWallet.sol#L7) should be immutable 

src/vulnerable/VulnerableWallet.sol#L7


 - [ ] ID-39
[VulnerableVoucherVault.owner](src/vulnerable/VulnerableVoucherVault.sol#L13) should be immutable 

src/vulnerable/VulnerableVoucherVault.sol#L13


 - [ ] ID-40
[DoSAttacker.auction](src/attackers/DoSAttacker.sol#L10) should be immutable 

src/attackers/DoSAttacker.sol#L10


 - [ ] ID-41
[FixedVoucherVault.owner](src/fixed/FixedVoucherVault.sol#L17) should be immutable 

src/fixed/FixedVoucherVault.sol#L17


 - [ ] ID-42
[TxOriginAttacker.hacker](src/attackers/TxOriginAttacker.sol#L11) should be immutable 

src/attackers/TxOriginAttacker.sol#L11


