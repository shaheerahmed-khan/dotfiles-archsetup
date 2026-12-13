---
name: blockchain
description: "Use for blockchain development: smart contracts, Web3, DeFi, NFTs. Trigger on 'blockchain', 'Web3', 'Solidity', 'smart contract', 'DeFi', 'NFT', 'Ethereum', 'Solana', 'Hardhat', 'ethers.js'."
---

# Blockchain & Web3

Smart contract development, DApps, DeFi protocols, and Web3 integration.

## Tech Stack

```
Smart Contracts: Solidity / Rust (Solana) / Vyper
Development:     Hardhat / Foundry / Anchor (Solana)
Testing:         Hardhat Test / Foundry Forge / Chai
Frontend:        ethers.js / wagmi / viem / RainbowKit
Networks:        Ethereum / Polygon / Arbitrum / Base / Solana
Storage:         IPFS / Arweave / Filecoin
```

## Solidity Smart Contract

```solidity
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import "@openzeppelin/contracts/access/Ownable.sol";

contract MyToken is ERC20, Ownable {
    uint256 public constant MAX_SUPPLY = 1_000_000 * 10**18;

    constructor() ERC20("MyToken", "MTK") Ownable(msg.sender) {
        _mint(msg.sender, 100_000 * 10**18);
    }

    function mint(address to, uint256 amount) public onlyOwner {
        require(totalSupply() + amount <= MAX_SUPPLY, "Exceeds max supply");
        _mint(to, amount);
    }

    function burn(uint256 amount) public {
        _burn(msg.sender, amount);
    }
}
```

## Hardhat Project

```javascript
// hardhat.config.js
require("@nomicfoundation/hardhat-toolbox");

module.exports = {
  solidity: {
    version: "0.8.20",
    settings: {
      optimizer: { enabled: true, runs: 200 }
    }
  },
  networks: {
    sepolia: {
      url: process.env.SEPOLIA_RPC_URL,
      accounts: [process.env.PRIVATE_KEY]
    }
  }
};
```

## Testing

```javascript
const { expect } = require("chai");
const { ethers } = require("hardhat");

describe("MyToken", function () {
  let token, owner, addr1;

  beforeEach(async function () {
    [owner, addr1] = await ethers.getSigners();
    const Token = await ethers.getContractFactory("MyToken");
    token = await Token.deploy();
  });

  it("Should mint tokens correctly", async function () {
    await token.mint(addr1.address, ethers.parseEther("1000"));
    expect(await token.balanceOf(addr1.address)).to.equal(ethers.parseEther("1000"));
  });

  it("Should fail if non-owner tries to mint", async function () {
    await expect(
      token.connect(addr1).mint(addr1.address, ethers.parseEther("1000"))
    ).to.be.revertedWithCustomError(token, "OwnableUnauthorizedAccount");
  });
});
```

## Frontend Integration (ethers.js)

```typescript
import { BrowserProvider, Contract } from 'ethers';

const ABI = [...]; // Contract ABI
const ADDRESS = '0x...';

async function connectWallet() {
  if (!window.ethereum) throw new Error('No wallet found');
  const provider = new BrowserProvider(window.ethereum);
  const signer = await provider.getSigner();
  const contract = new Contract(ADDRESS, ABI, signer);

  // Read
  const balance = await contract.balanceOf(signer.address);

  // Write
  const tx = await contract.transfer(addr1, ethers.parseEther("100"));
  await tx.wait();

  return { balance, tx };
}
```

## Security Checklist

```
✓ Use OpenZeppelin for standard patterns (ERC20, Ownable, Pausable)
✓ Run Slither / Mythril static analysis
✓ Write comprehensive tests (>95% coverage)
✓ Get audit before mainnet deployment
✓ Implement emergency pause mechanism
✓ Use timelock for admin functions
✓ Check for reentrancy, integer overflow, front-running
✓ Use checks-effects-interactions pattern
✓ Verify contracts on Etherscan
```

## Free Tools

| Tool | Purpose |
|------|---------|
| Hardhat | Development environment |
| Foundry | Fast Solidity testing |
| Remix | Browser-based IDE |
| OpenZeppelin | Audited contract library |
| Etherscan | Block explorer |
| Sepolia testnet | Free test ETH |
| IPFS | Decentralized storage |
| The Graph | Blockchain data indexing |

## Integration Points

| Pair With | For |
|-----------|-----|
| `api-design` | DApp backend APIs |
| `ts-best-practices` | Frontend Web3 code |
| `security-audit` | Smart contract auditing |
| `test-strategy` | Contract test patterns |
