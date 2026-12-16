<div align="center">

# UUPS Upgradeable Proxy

**A practical implementation of upgradeable smart contract architecture using Solidity, Foundry, and OpenZeppelin.**

[![Solidity](https://img.shields.io/badge/Solidity-0.8.31%2B-363636?logo=solidity)](https://soliditylang.org/)
[![Foundry](https://img.shields.io/badge/Framework-Foundry-black?logo=ethereum)](https://book.getfoundry.sh/)
[![OpenZeppelin](https://img.shields.io/badge/Security-OpenZeppelin-4E5EE4?logo=openzeppelin)](https://www.openzeppelin.com/)
[![Network](https://img.shields.io/badge/Network-Sepolia-6F4CFF?logo=ethereum)](https://sepolia.etherscan.io/)

**[GitHub Repository](https://github.com/Hassan5737/uups) · [Proxy on Etherscan](https://sepolia.etherscan.io/address/0x420461788feeB80B55FFf1e5c65d6BD3e0F83b63)**

</div>

---

## Table of Contents

- [Overview](#overview)
- [Why Upgradeable Smart Contracts?](#why-upgradeable-smart-contracts)
- [UUPS Architecture](#uups-architecture)
  - [The Proxy and the Implementation](#the-proxy-and-the-implementation)
  - [How `delegatecall` Works](#how-delegatecall-works)
  - [Why ERC-1967 Storage Slots Matter](#why-erc-1967-storage-slots-matter)
  - [Why UUPS Instead of Transparent Proxy?](#why-uups-instead-of-transparent-proxy)
- [How the Upgrade Lifecycle Works](#how-the-upgrade-lifecycle-works)
- [Implementation Details](#implementation-details)
  - [Initialization](#initialization)
  - [Upgrade Authorization](#upgrade-authorization)
  - [Storage Layout Compatibility](#storage-layout-compatibility)
- [Project Architecture](#project-architecture)
- [Technology Stack](#technology-stack)
- [Getting Started](#getting-started)
- [Configuration](#configuration)
- [Deployment and Upgrade Scripts](#deployment-and-upgrade-scripts)
- [Deployment Results](#deployment-results)
- [On-chain Verification](#on-chain-verification)
- [Verifying State Through the Proxy](#verifying-state-through-the-proxy)
- [Security Considerations](#security-considerations)
- [Key Engineering Takeaways](#key-engineering-takeaways)
- [Further Reading](#further-reading)
- [Author](#author)

---

## Overview

Smart contracts are immutable by default. Once a contract is deployed, its runtime bytecode cannot simply be replaced at the same address. This immutability is valuable because it makes deployed behavior predictable, but it also creates an engineering challenge: how can a protocol introduce improvements, fix implementation bugs, or extend functionality without forcing users and integrations to move to an entirely new contract address?

This project explores that problem through the **Universal Upgradeable Proxy Standard (UUPS)**.

The implementation separates persistent contract state from the code that operates on that state. Users interact with a proxy whose address remains stable, while the proxy delegates execution to a replaceable implementation contract. The first implementation, `BoxV1`, is deployed behind an `ERC1967Proxy`; the proxy is then upgraded to `BoxV2` while retaining its address.

The project was built with Foundry and OpenZeppelin's Foundry Upgrades library. Both implementations and the proxy were deployed to Ethereum Sepolia, and all three deployed contracts were successfully verified on Etherscan.

### Project outcomes

- Implemented a UUPS upgradeable contract using OpenZeppelin's upgradeable modules.
- Used an initializer instead of a constructor to initialize proxy-owned application state.
- Disabled initializers on the implementation contract to prevent direct initialization.
- Deployed a `BoxV1` implementation and an `ERC1967Proxy` in one deployment workflow.
- Added `BoxV2` with an additional state variable while retaining the existing variable ordering.
- Performed an on-chain UUPS upgrade using `upgradeToAndCall` through OpenZeppelin's upgrade tooling.
- Used OpenZeppelin's upgrade-safety validation as part of deployment and upgrade scripts.
- Verified the V1 implementation, proxy, and V2 implementation on Etherscan.

> **Deployment status:** The V1 deployment, proxy deployment, V2 implementation deployment, and proxy upgrade all completed successfully on Sepolia. Etherscan reports successful source verification for all three contract addresses. A separate post-upgrade `cast call` proving the stored `value` is still `42` is included below as a final state-verification step; the deployment logs alone do not contain that read result.

---

## Why Upgradeable Smart Contracts?

An ordinary contract combines two things at one address:

1. **State** — storage variables and the data users depend on.
2. **Logic** — the functions that read and modify that state.

After deployment, the contract's bytecode is fixed. A new version can be deployed, but that new contract has a different address and its own storage. Existing users, integrations, permissions, and application references do not automatically move to it.

A proxy architecture separates these responsibilities:

- The **proxy** is the permanent interaction point and owns the persistent storage.
- The **implementation** contains the application logic.
- The proxy forwards calls to the implementation using `delegatecall`.
- An authorized upgrade changes which implementation address the proxy points to, without replacing the proxy or migrating its storage to a new address.

The objective is not to make contracts casually mutable. It is to establish a controlled upgrade mechanism with explicit authorization and strict storage-compatibility requirements.

## UUPS Architecture

UUPS is a proxy pattern in which the upgrade mechanism lives in the implementation contract rather than in a separate, upgrade-admin layer inside the proxy.

This project uses three main components:

| Component | Responsibility |
|---|---|
| `ERC1967Proxy` | Keeps the stable address and persistent application storage; delegates calls to the current implementation. |
| `BoxV1` / `BoxV2` | Contains the application logic and the UUPS upgrade functionality. |
| `UUPSUpgradeable` | Supplies the UUPS upgrade mechanism and checks that an upgrade is performed through the expected proxy context. |

### The Proxy and the Implementation

The proxy is the address that users and frontends should call. It stores the address of the current implementation in a dedicated ERC-1967 storage slot.

The implementation is a separate deployed contract. Its bytecode supplies the functions, but normal calls made through the proxy operate on the proxy's storage rather than the implementation's storage.

At the beginning of this project, the proxy points to `BoxV1`. After the upgrade, the same proxy points to `BoxV2`:

```text
                         Before the upgrade

User / EOA
    |
    | call (proxy address)
    v
+---------------------------+
|       ERC1967Proxy        |
|                           |
|  Persistent application   |
|  storage                  |
|                           |
|  Implementation slot ---- | ----> BoxV1
+---------------------------+
              |
              | delegatecall
              v
+---------------------------+
|           BoxV1           |
|       Application logic   |
+---------------------------+


                          After the upgrade

User / EOA
    |
    | call (same proxy address)
    v
+---------------------------+
|       ERC1967Proxy        |
|                           |
|  Same persistent storage  |
|                           |
|  Implementation slot ---- | ----> BoxV2
+---------------------------+
              |
              | delegatecall
              v
+---------------------------+
|           BoxV2           |
|  Original logic + new     |
|  functionality            |
+---------------------------+
```

The key point is that **the proxy address and its storage remain in place; only the implementation reference changes**.

### How `delegatecall` Works

`delegatecall` is the mechanism that makes this separation possible.

When a user calls a function on the proxy, the proxy's fallback logic forwards the call to the current implementation using `delegatecall`. The EVM executes the implementation's code while preserving the proxy's execution context.

In practical terms:

- `address(this)` is the proxy address during delegated execution.
- Storage reads and writes target the proxy's storage.
- `msg.sender` remains the original external caller.
- `msg.value` is preserved for payable calls.
- The implementation provides the code, but does not become the owner of the proxy's application state.

This is why a call to `value()` through the proxy reads the value stored at the proxy address, even though the function's bytecode comes from `BoxV1` or `BoxV2`.

It also explains why storage layout is a critical upgrade concern: the new implementation interprets the same storage locations that the previous implementation used.

### Why ERC-1967 Storage Slots Matter

A proxy and its implementation must store different kinds of information without accidentally overwriting each other's data.

ERC-1967 standardizes dedicated, deterministic storage slots for proxy metadata, including the implementation address. The implementation slot is derived from the hash of the `eip1967.proxy.implementation` identifier, minus one.

Using a dedicated slot helps avoid collisions with ordinary application variables such as `value` and `version`.

The proxy's implementation pointer is therefore kept outside the normal sequential storage layout used by the application contract.

Reference: [EIP-1967: Standard Proxy Storage Slots](https://eips.ethereum.org/EIPS/eip-1967).

### Why UUPS Instead of Transparent Proxy?

Both UUPS and Transparent Proxy architectures can provide upgradeability, but they place upgrade responsibilities differently.

| Aspect | UUPS | Transparent Proxy |
|---|---|---|
| Upgrade mechanism | Implemented in the logic contract | Implemented in the proxy/admin architecture |
| Proxy contract | Uses a relatively minimal ERC-1967 proxy | Uses a proxy with transparent-admin behavior |
| Upgrade authorization | Defined by the implementation's `_authorizeUpgrade` | Managed through the proxy admin |
| Upgrade logic in new implementation | Must be retained for future upgrades | Not required in the implementation in the same way |
| Main design consideration | Correct authorization and preserving upgrade capability | Correct proxy-admin management and admin separation |

This project uses UUPS to study how upgrade authorization can be enforced directly by the implementation. The trade-off is important: a future implementation must preserve a valid and secure upgrade path. Removing or incorrectly implementing the upgrade mechanism can permanently prevent future upgrades.

---

## How the Upgrade Lifecycle Works

The project follows a two-version lifecycle.

### 1. Build `BoxV1`

`BoxV1` is the initial application implementation. It inherits the OpenZeppelin upgradeable modules needed for initialization, UUPS functionality, and ownership-based authorization.

The application state begins with:

```solidity
uint256 public value;
```

Its initializer sets the initial value to `42` and initializes ownership in the proxy's storage context.

### 2. Deploy the implementation and proxy

The deployment script calls `Upgrades.deployUUPSProxy` with:

- The implementation contract identifier: `BoxV1.sol:BoxV1`.
- ABI-encoded initializer data for `BoxV1.initialize(42)`.

The OpenZeppelin library deploys the implementation and then deploys an ERC-1967 proxy configured to point to it. The initializer data is executed during proxy construction, so the initial state is written to the proxy rather than to the standalone implementation.

### 3. Build `BoxV2`

`BoxV2` preserves the original application state variable and appends a new variable:

```solidity
uint256 public value;
uint256 public version;
```

The new `version` field is appended after `value`; it is not inserted before or between existing application state variables. This is essential because the proxy retains its existing storage when the implementation changes.

The V2 contract includes the reference annotation:

```solidity
/// @custom:oz-upgrades-from BoxV1
```

This tells OpenZeppelin's upgrade tooling which previous implementation should be used as the reference during upgrade-safety validation.

### 4. Upgrade the existing proxy

The upgrade script reads the proxy address from `PROXY_ADDRESS` and calls:

```solidity
Upgrades.upgradeProxy(
    proxy,
    "BoxV2.sol:BoxV2",
    ""
);
```

The empty bytes argument means that no additional function, such as a `reinitializer`, is called as part of the upgrade.

The upgrade transaction invokes the UUPS upgrade path exposed by the current implementation. The implementation reference stored in the ERC-1967 slot is updated to the new V2 implementation. Subsequent calls through the same proxy are therefore executed using `BoxV2` logic.

### 5. Keep the proxy address

The address users interact with remains:

```text
0x420461788feeB80B55FFf1e5c65d6BD3e0F83b63
```

The V2 implementation is a new contract deployment, but users do not need to switch to its address when interacting with the application. They continue to call the proxy.

---

## Implementation Details

### Initialization

Upgradeable implementations should not rely on constructors to initialize application state for proxy users.

A constructor executes in the context of the implementation contract's own deployment. It does not initialize the proxy's storage. For that reason, upgradeable contracts use initializer functions instead of regular constructors for application setup.

The project uses OpenZeppelin's `Initializable` and an initializer similar to:

```solidity
function initialize(uint256 _value) public initializer {
    __Ownable_init(msg.sender);
    value = _value;
}
```

The `initializer` modifier ensures that the initialization function can only be successfully executed once in a given storage context. When the proxy is deployed, the encoded initializer call is executed through the proxy, setting the initial `value` and owner in proxy storage.

The implementation constructor uses:

```solidity
/// @custom:oz-upgrades-unsafe-allow constructor
constructor() {
    _disableInitializers();
}
```

This locks the standalone implementation against direct initialization. The proxy remains initializable because it has a separate storage context.

### Upgrade Authorization

The implementation overrides OpenZeppelin's authorization hook:

```solidity
function _authorizeUpgrade(address) internal override onlyOwner {}
```

The `onlyOwner` modifier restricts upgrades to the owner stored in the proxy's state. In this project, ownership is initialized during proxy initialization.

The UUPS implementation exposes the upgrade operation, but the authorization hook determines who is permitted to use it. The access-control rule is therefore part of the implementation's security model and must be preserved deliberately in future versions.

### Storage Layout Compatibility

Storage compatibility is one of the most important requirements in proxy-based systems.

The proxy does not receive a fresh application storage area when it is upgraded. Instead, the new implementation reads and writes the same storage locations previously used by the old implementation.

For this reason, an upgrade must preserve the meaning of existing storage slots.

Typical unsafe changes include:

- Reordering existing state variables.
- Changing the type of an existing variable.
- Removing an existing variable and reusing its slot for another purpose.
- Inserting a new variable before existing variables.
- Changing inheritance in a way that changes the resulting storage layout.

This project's V2 keeps `value` in its existing position and appends `version` after it. OpenZeppelin's Foundry Upgrades validation is used during the upgrade workflow to compare the V2 implementation against the V1 reference.

A successful validation is an important safety check, but it does not replace a complete test suite. Production upgrade workflows should also test state preservation, access control, and the behavior of every new or modified function.

---

## Project Architecture

```text
uups/
├── src/
│   ├── BoxV1.sol
│   └── BoxV2.sol
├── script/
│   ├── DeployBox.s.sol
│   └── UpgradeBox.s.sol
├── lib/
│   ├── forge-std/
│   ├── openzeppelin-contracts-upgradeable/
│   ├── openzeppelin-foundry-upgrades/
│   └── ...
├── .env.example
├── .gitignore
├── foundry.toml
├── Makefile
└── README.md
```

Generated build artifacts, local environment secrets, and broadcast/cache data should remain excluded from version control.

## Technology Stack

| Technology | Purpose |
|---|---|
| **Solidity** | Smart contract implementation language. |
| **Foundry** | Compilation, scripting, broadcasting, and local development workflow. |
| **Forge** | Solidity compiler orchestration and script execution. |
| **Cast** | Wallet utilities and direct blockchain interaction. |
| **OpenZeppelin Contracts Upgradeable** | Initializable, ownership, and UUPS upgrade modules. |
| **OpenZeppelin Foundry Upgrades** | Proxy deployment, upgrade execution, and upgrade-safety validation. |
| **Ethereum Sepolia** | Public test network used for deployment and upgrade demonstration. |
| **Etherscan** | Contract source-code verification and transaction inspection. |

---

## Getting Started

### Prerequisites

Install the following tools before working with the project:

- [Git](https://git-scm.com/)
- [Foundry](https://getfoundry.sh/)
- [Node.js and npm](https://nodejs.org/) — used by OpenZeppelin's validation tooling when required.
- A Sepolia RPC endpoint.
- An Etherscan API key for source verification.
- A Cast keystore account funded with Sepolia ETH.

### Clone the repository

```bash
git clone https://github.com/Hassan5737/uups.git
cd uups
```

### Install dependencies

The project uses `forge-std`, OpenZeppelin Contracts Upgradeable, and OpenZeppelin Foundry Upgrades. The OpenZeppelin Foundry Upgrades package also brings the dependencies required by its tooling.

For a fresh setup, install the dependencies using the project's intended OpenZeppelin Contracts version and the installation instructions in the official documentation:

```bash
forge install foundry-rs/forge-std --no-git
forge install OpenZeppelin/openzeppelin-contracts-upgradeable --no-git
forge install OpenZeppelin/openzeppelin-foundry-upgrades --no-git
```

> Keep the OpenZeppelin package versions compatible. For OpenZeppelin Contracts v5, the Foundry remappings should resolve both the regular and upgradeable contracts from the matching dependency tree, as configured below.

### Build

```bash
forge clean
forge build
```

To force a complete recompilation:

```bash
forge build --force
```

---

## Configuration

### Foundry configuration

The project enables AST output, build information, and storage-layout output because OpenZeppelin's upgrade-safety tooling uses compiler build information to inspect and compare implementations.

A representative `foundry.toml` configuration is:

```toml
[profile.default]
src = "src"
out = "out"
libs = ["lib"]

ffi = true
ast = true
build_info = true
extra_output = ["storageLayout"]

remappings = [
    "@openzeppelin/contracts/=lib/openzeppelin-contracts-upgradeable/lib/openzeppelin-contracts/contracts/",
    "@openzeppelin/contracts-upgradeable/=lib/openzeppelin-contracts-upgradeable/contracts/"
]
```

The OpenZeppelin remappings intentionally point to the matching contracts dependency inside the upgradeable package. This avoids accidentally compiling against mismatched OpenZeppelin Contracts versions.

### Environment variables

Create a local `.env` file in the repository root:

```bash
SEPOLIA_RPC_URL=your_sepolia_rpc_url
ETHERSCAN_API_KEY=your_etherscan_api_key
ACCOUNT=hassanAccount
PROXY_ADDRESS=0x420461788feeB80B55FFf1e5c65d6BD3e0F83b63
```

The account name refers to a Cast keystore account. This project uses the keystore instead of placing a raw private key in the environment file.

Create the account with Cast if needed:

```bash
cast wallet list
cast wallet address --account hassanAccount
```

The `.env` file must never be committed. Keep an `.env.example` with empty values or safe placeholders for other developers.

---

## Deployment and Upgrade Scripts

The repository uses a Makefile to provide short, repeatable commands for deployment and upgrades.

### Makefile

```makefile
-include .env
export

.PHONY: deploy upgrade

deploy:
	@forge script script/DeployBox.s.sol \
		--rpc-url $(SEPOLIA_RPC_URL) \
		--account $(ACCOUNT) \
		--sender $$(cast wallet address --account $(ACCOUNT)) \
		--broadcast \
		--verify \
		--etherscan-api-key $(ETHERSCAN_API_KEY)

upgrade:
	@forge script script/UpgradeBox.s.sol \
		--rpc-url $(SEPOLIA_RPC_URL) \
		--account $(ACCOUNT) \
		--sender $$(cast wallet address --account $(ACCOUNT)) \
		--broadcast \
		--verify \
		--etherscan-api-key $(ETHERSCAN_API_KEY)
```

> Makefile recipe indentation must use tabs. The `--sender` value is derived from the selected Cast account so the broadcast sender is explicit, including for the owner-authorized upgrade.

### Deploying V1 and the proxy

The deployment script uses `Upgrades.deployUUPSProxy`:

```solidity
address proxy = Upgrades.deployUUPSProxy(
    "BoxV1.sol:BoxV1",
    abi.encodeCall(BoxV1.initialize, (42))
);
```

The initializer data sets the initial `value` to `42`. The deployment produces two contracts:

1. The `BoxV1` implementation.
2. The `ERC1967Proxy`, initialized to point to `BoxV1`.

Run:

```bash
make deploy
```

### Upgrading to V2

The upgrade script reads the proxy address from the environment:

```solidity
address proxy = vm.envAddress("PROXY_ADDRESS");
```

It then calls:

```solidity
Upgrades.upgradeProxy(
    proxy,
    "BoxV2.sol:BoxV2",
    ""
);
```

The empty bytes argument indicates that no extra function call is required during the upgrade.

Run:

```bash
make upgrade
```

The upgrade deploys the new V2 implementation and updates the implementation reference stored by the existing proxy. The proxy itself is not redeployed.

---

## Deployment Results

The following deployment data was captured from the successful Foundry broadcast output.

### Network

| Field | Value |
|---|---|
| Network | Ethereum Sepolia |
| Chain ID | `11155111` |
| Compiler reported by Foundry | `0.8.37` |
| Solidity pragma | `^0.8.31` |
| EVM version reported during verification | `osaka` |

### Contract addresses

| Contract | Address | Etherscan |
|---|---|---|
| `ERC1967Proxy` | `0x420461788feeB80B55FFf1e5c65d6BD3e0F83b63` | [View proxy](https://sepolia.etherscan.io/address/0x420461788feeB80B55FFf1e5c65d6BD3e0F83b63) |
| `BoxV1` implementation | `0xb38D211631E1F99Bc93F549Bc6a9E6420f459B54` | [View V1](https://sepolia.etherscan.io/address/0xb38D211631E1F99Bc93F549Bc6a9E6420f459B54) |
| `BoxV2` implementation | `0x5322C179D22fe23176eCD7Dd73BCb3C96f2B12Cb` | [View V2](https://sepolia.etherscan.io/address/0x5322C179D22fe23176eCD7Dd73BCb3C96f2B12Cb) |

### Deployment and upgrade transactions

| Operation | Transaction hash | Details |
|---|---|---|
| Deploy `BoxV1` implementation | `0x911fedcef4cb04c7a274688d5b1f5a57d7797dc540e3d96fb205b786625d4ab5` | [View transaction](https://sepolia.etherscan.io/tx/0x911fedcef4cb04c7a274688d5b1f5a57d7797dc540e3d96fb205b786625d4ab5) |
| Deploy `ERC1967Proxy` | `0x6c2d4bf6f0371d7a0a3487bb70de8fdbe8d3e8c50bb4d5502735e17cf528e291` | [View transaction](https://sepolia.etherscan.io/tx/0x6c2d4bf6f0371d7a0a3487bb70de8fdbe8d3e8c50bb4d5502735e17cf528e291) |
| Deploy `BoxV2` implementation | `0x504c133113ae97abaa246fe8d1d0c849183fbf90d89c38900589fbf60106c525` | [View transaction](https://sepolia.etherscan.io/tx/0x504c133113ae97abaa246fe8d1d0c849183fbf90d89c38900589fbf60106c525) |
| Upgrade proxy to `BoxV2` | `0x659ba05e311b1f354760f3976cdd8d307d2c2600ffa80aac817f3e93f398c91f` | [View transaction](https://sepolia.etherscan.io/tx/0x659ba05e311b1f354760f3976cdd8d307d2c2600ffa80aac817f3e93f398c91f) |

The V1 implementation and proxy were deployed in block `12346315`. The V2 implementation deployment and proxy upgrade were included in block `12346486`, according to the supplied broadcast logs.

### Reported Sepolia gas costs

| Stage | Reported total paid |
|---|---:|
| V1 implementation + proxy deployment | `0.000016364062791549 ETH` |
| V2 implementation deployment + proxy upgrade | `0.000013515331684442 ETH` |
| **Combined reported total** | **`0.000029879394475991 ETH`** |

These are the amounts reported by the deployment outputs and are specific to the recorded Sepolia transactions.

---

## On-chain Verification

Etherscan returned `Pass - Verified` for all three deployed contracts.

| Contract | Verification status | Link |
|---|---|---|
| `BoxV1` implementation | Verified | [Etherscan](https://sepolia.etherscan.io/address/0xb38D211631E1F99Bc93F549Bc6a9E6420f459B54) |
| `ERC1967Proxy` | Verified | [Etherscan](https://sepolia.etherscan.io/address/0x420461788feeB80B55FFf1e5c65d6BD3e0F83b63) |
| `BoxV2` implementation | Verified | [Etherscan](https://sepolia.etherscan.io/address/0x5322C179D22fe23176eCD7Dd73BCb3C96f2B12Cb) |

Sourcify verification jobs were also submitted:

- [BoxV1 verification job](https://sourcify.dev/server/verify-ui/jobs/c1b67f21-68ca-4697-a3ab-5c416200582b)
- [ERC1967Proxy verification job](https://sourcify.dev/server/verify-ui/jobs/4468865e-ce2c-4c04-906c-fbdad5c9e696)
- [BoxV2 verification job](https://sourcify.dev/server/verify-ui/jobs/073e0039-ec95-41b2-aede-507670324839)

The confirmed verification result in the deployment output is the successful Etherscan verification for all three contracts. Sourcify links above are the submitted job pages; no final Sourcify completion result is asserted here.

---

## Verifying State Through the Proxy

After an upgrade, application reads should be made against the **proxy address**, not directly against the new implementation. This is how the read accesses the persistent storage used by the application.

Load the environment variables:

```bash
source .env
```

Read the original state through the proxy:

```bash
cast call "$PROXY_ADDRESS" "value()(uint256)" --rpc-url "$SEPOLIA_RPC_URL"
```

The expected value immediately after the upgrade is `42`, because the upgrade script did not execute a reinitializer or overwrite the existing value.

Read the newly added V2 variable:

```bash
cast call "$PROXY_ADDRESS" "version()(uint256)" --rpc-url "$SEPOLIA_RPC_URL"
```

The expected initial value of `version` is `0`. Solidity initializes a newly introduced storage slot to its default value; the V2 `setValue` function sets it to `2` when that function is called.

Read the owner stored in the proxy context:

```bash
cast call "$PROXY_ADDRESS" "owner()(address)" --rpc-url "$SEPOLIA_RPC_URL"
```

These calls provide a direct way to confirm the live proxy's state and ownership after the upgrade.

---

## Security Considerations

Upgradeable contracts introduce an additional trust and maintenance boundary: whoever controls upgrade authorization can change the logic executed by the proxy. That makes the upgrade path itself a critical part of the system's security model.

This project demonstrates several important safeguards and practices:

- **Implementation initialization lock:** `_disableInitializers()` prevents the standalone implementation from being initialized independently.
- **One-time proxy initialization:** the proxy receives encoded initializer calldata during deployment.
- **Owner-gated upgrades:** `_authorizeUpgrade` uses `onlyOwner` to restrict the UUPS upgrade operation.
- **Storage-layout validation:** OpenZeppelin Foundry Upgrades compares the new implementation against the declared V1 reference before allowing the scripted upgrade.
- **Standardized implementation slot:** ERC-1967 keeps proxy implementation metadata in a dedicated storage slot.
- **Verified source code:** the V1 implementation, proxy, and V2 implementation have successful Etherscan verification results.

### Important scope note

In the demonstrated V2 implementation, `setValue` is declared `external` without an access-control modifier. Therefore, the example's owner restriction protects upgrades; it does not make every application function owner-only. This is intentional for a small upgradeability demonstration, but a production application should define and enforce the appropriate permissions for every state-changing function.

A production-ready system should also include a thorough automated test suite covering at least:

- Initialization through the proxy and prevention of repeated initialization.
- Ownership assignment and unauthorized upgrade attempts.
- Successful upgrades by the authorized owner.
- State preservation across every implementation version.
- Storage-layout compatibility for every future version.
- New V2 functionality and its authorization rules.
- Recovery, monitoring, and operational procedures for upgrade ownership.

Upgrade authority should be protected appropriately for the intended risk level, for example with a multisignature wallet and a controlled upgrade process rather than an unprotected development key.

---

## Key Engineering Takeaways

This project demonstrates that upgradeability is not simply a matter of deploying another contract. It requires understanding how code execution, storage ownership, initialization, authorization, and storage compatibility fit together.

The main lessons are:

1. **A proxy provides a stable interaction address.** The implementation can change while users continue interacting with the same proxy.
2. **`delegatecall` separates code from state.** Implementation code executes against the proxy's storage and execution context.
3. **Initialization must happen in proxy storage.** Upgradeable contracts use initializer functions rather than relying on implementation constructors for application setup.
4. **The upgrade path belongs to the implementation in UUPS.** `_authorizeUpgrade` is a critical access-control boundary.
5. **Storage layout is part of the contract's compatibility interface.** New variables should be appended without changing the meaning or position of existing state.
6. **Automated validation is essential but not sufficient.** Upgrade-safety checks should be accompanied by tests and post-upgrade state verification.
7. **The proxy is the application address.** After upgrading, users and integrations should continue calling the proxy rather than the implementation address.

---

## Further Reading

- [EIP-1822: Universal Upgradeable Proxy Standard](https://eips.ethereum.org/EIPS/eip-1822)
- [EIP-1967: Proxy Storage Slots](https://eips.ethereum.org/EIPS/eip-1967)
- [OpenZeppelin — Using with Foundry](https://docs.openzeppelin.com/upgrades-plugins/foundry/foundry-upgrades)
- [OpenZeppelin — Foundry Upgrades API](https://docs.openzeppelin.com/upgrades-plugins/foundry/api/upgrades)
- [OpenZeppelin — Proxy Contracts](https://docs.openzeppelin.com/contracts/5.x/api/proxy)
- [OpenZeppelin — UUPS Upgradeability FAQ](https://docs.openzeppelin.com/upgrades-plugins/faq)
- [Foundry Book](https://book.getfoundry.sh/)
- [Solidity Documentation](https://docs.soliditylang.org/)

---

## Author

**Hassan Ahmed Hassan**

- GitHub: [@Hassan5737](https://github.com/Hassan5737)
- LinkedIn: [Hassan Ahmed](https://www.linkedin.com/in/hassan-ahmed-assad/)
- Project repository: [github.com/Hassan5737/uups](https://github.com/Hassan5737/uups)

---

<div align="center">

**Built to understand the engineering behind upgradeable smart contracts — not just to execute an upgrade.**

</div>
