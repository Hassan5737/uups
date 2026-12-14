# UUPS Upgradeable Proxy

A hands-on implementation of the UUPS (Universal Upgradeable Proxy Standard) pattern using Solidity, Foundry, and OpenZeppelin.

## Overview

Smart contracts deployed on Ethereum are generally immutable, making it difficult to introduce bug fixes, improvements, or new features without deploying new contracts.

Upgradeable proxy patterns address this limitation by separating contract storage from implementation logic.

This project focuses on understanding and implementing the UUPS upgradeability pattern, exploring how implementation contracts can be upgraded while preserving the proxy's address and existing state.

The implementation is being developed incrementally, from the V1 implementation and proxy deployment to upgrading the system to V2.

## Learning Objectives

- Understand the UUPS upgradeability architecture.
- Explore how proxy contracts interact with implementation contracts.
- Implement upgradeable contracts using OpenZeppelin.
- Understand initialization and its role in proxy-based systems.
- Preserve storage compatibility across implementation upgrades.
- Deploy implementation and proxy contracts using Foundry.
- Upgrade from V1 to V2 while preserving existing state.
- Test upgrade authorization and storage preservation.

## Project Roadmap

### 1. UUPS Fundamentals

- [ ] Understand UUPS architecture.
- [ ] Explore UUPS implementation with Foundry.

### 2. V1 Implementation

- [ ] Build the V1 implementation contract.
- [ ] Implement initialization logic.
- [ ] Add upgrade authorization.

### 3. Deployment

- [ ] Create the V1 deployment script.
- [ ] Deploy the V1 implementation.
- [ ] Deploy and initialize the proxy.

### 4. Upgrading to V2

- [ ] Implement V2.
- [ ] Create the upgrade script.
- [ ] Upgrade the proxy to V2.
- [ ] Verify that existing state is preserved.

## Technology Stack

- Solidity
- Foundry
- OpenZeppelin Contracts
- Ethereum Virtual Machine (EVM)

## Repository Structure

```text
uups/
├── src/
├── test/
├── script/
├── lib/
├── foundry.toml
├── .gitignore
└── README.md
```

The structure will evolve as the project progresses.

## Testing

Foundry will be used to write and run tests covering:

- Contract initialization.
- Proxy deployment.
- Upgrade authorization.
- Implementation upgrades.
- Storage preservation between versions.

## Development Approach

The project focuses on understanding the mechanics behind upgradeability rather than simply using existing abstractions.

Each stage will include practical implementation, testing, and documentation of the engineering decisions involved.

## Project Status

In Progress

This project is part of my Blockchain & Web3 engineering journey, focusing on upgradeable smart contract architecture and practical UUPS implementation.

## Author

Hassan Ahmed Hassan

- GitHub: [Hassan5737](https://github.com/Hassan5737)
- LinkedIn: [Hassan Ahmed](https://www.linkedin.com/in/hassan-ahmed-assad/)