# Arena Two Smart Contracts

Solidity contracts and a Foundry workspace for Arena Two: ERC20 token (ATWO), Membership NFT, Staking, Voting, OGPass NFT and Sale, Presale, Public Sale, and Distributor.

## Requirements

- Foundry (forge, cast, anvil). Install: https://book.getfoundry.sh/getting-started/installation
- A .env file with at least `DEPLOYER_PRIVATE_KEY` and network RPCs (e.g. `BASE_SEPOLIA_RPC_URL`, `BASE_MAINNET_RPC_URL`). Foundry auto-loads `.env` [[memory:8749822]].

## Project structure

- `src/contracts/`:
  - `ATWO.sol`: ERC20 token with burn capability
  - `ATWOMemberNFT.sol`: ERC721 membership token (UUPS)
  - `ATWOStaking.sol`: staking contract (UUPS); requires member NFT and league window
  - `ATWOVoting.sol`: voting contract (UUPS); ATWO per-vote pricing, event-only tally
  - `ATWOOGPass.sol`: OGPass ERC721 NFT (UUPS)
  - `ATWOOGPassSale.sol`: OGPass sale contract (UUPS)
  - `ATWOPresale.sol`: Token presale (UUPS)
  - `ATWOPublicSale.sol`: Token public sale (UUPS)
  - `ATWODistributor.sol`: Token distributor/claimer (UUPS)
- `src/interfaces/`: shared interfaces, custom errors, and events
- `test/`: tests grouped by contract (`staking/`, `token/`, `membership/`, `voting/`)
- `script/`: per-contract Forge scripts in Solidity (`token/`, `membership/`, `staking/`, `voting/`)
- `scripts/`: shell wrappers to deploy/upgrade/manage each contract (token, membership, staking, voting, ogpass, presale, public, distributor)

## Quickstart

1. Clone and install Foundry

```bash
forge --version || curl -L https://foundry.paradigm.xyz | bash && foundryup
```

2. Install deps and build

```bash
forge build
```

3. Create `.env`

```bash
cp .env.example .env  # if available, otherwise create one with DEPLOYER_PRIVATE_KEY and ETH_RPC_URL
```

4. (Optional) Add RPC aliases to `foundry.toml`

```toml
[rpc_endpoints]
# Example aliases (adjust for Base)
testnet = "${BASE_SEPOLIA_RPC_URL}"
mainnet = "${BASE_MAINNET_RPC_URL}"
```

5. Run tests

```bash
forge test -vvv
```

6. Deploy via wrapper scripts (.sh). See section below.

## Common Foundry commands

- Build:

```bash
forge build
```

- Test (quick):

```bash
forge test
```

- Test with verbose traces:

```bash
forge test -vvv
```

- Coverage:

```bash
forge coverage
```

- Format:

```bash
forge fmt
```

## Deployment & operations

Use the convenience shell wrappers under `scripts/`. They load `.env`, validate inputs, and pick the correct RPC URL.

### Token (ATWO)

```bash
bash scripts/token/deploy_token.sh testnet
```

### Membership NFT

```bash
bash scripts/membership/deploy_membership.sh testnet
bash scripts/membership/upgrade_membership.sh testnet
```

### Staking (UUPS)

```bash
bash scripts/staking/deploy_staking.sh testnet
bash scripts/staking/manage_staking.sh testnet   # setters / windows
bash scripts/staking/upgrade_staking.sh testnet  # UUPS upgrade
```

### Voting (UUPS)

```bash
bash scripts/voting/deploy_voting.sh testnet
bash scripts/voting/manage_voting.sh testnet     # configuration
bash scripts/voting/upgrade_voting.sh testnet
```

### OGPass

```bash
bash scripts/ogpass/deploy_ogpass.sh testnet
bash scripts/ogpass/deploy_ogpass_sale.sh testnet
```

### Sales

```bash
bash scripts/presale/deploy_presale.sh testnet
bash scripts/presale/upgrade_presale.sh testnet

bash scripts/public/deploy_public_sale.sh testnet
bash scripts/public/upgrade_public_sale.sh testnet
```

### Distributor

```bash
bash scripts/distributor/deploy_distributor.sh testnet
bash scripts/distributor/upgrade_distributor.sh testnet
```

## Deployment Guide

This guide describes end-to-end deployment and configuration for Arena Two contracts.

### Prerequisites

Environment variables in `.env`:

```bash
DEPLOYER_PRIVATE_KEY=0x...
BASE_SEPOLIA_RPC_URL=https://...
BASE_MAINNET_RPC_URL=https://...
ETHERSCAN_API_KEY=...
```

Wallet prep:

- Ensure the deployer has sufficient funds on the target network.

### Deployment Order

1. Token (ATWO)
2. Membership NFT (ATWOMemberNFT)
3. Staking (ATWOStaking)
4. Voting (ATWOVoting)
5. OGPass (ATWOOGPass)
6. OGPass Sale (ATWOOGPassSale)
7. Presale (ATWOPresale)
8. Public Sale (ATWOPublicSale)
9. Distributor (ATWODistributor)

### Deployment Scripts (wrappers)

Run the following wrappers, replacing `testnet` with your network alias:

```bash
# Token
bash scripts/token/deploy_token.sh testnet

# Membership NFT
bash scripts/membership/deploy_membership.sh testnet

# Staking
bash scripts/staking/deploy_staking.sh testnet

# Voting
bash scripts/voting/deploy_voting.sh testnet

# OGPass
bash scripts/ogpass/deploy_ogpass.sh testnet
bash scripts/ogpass/deploy_ogpass_sale.sh testnet

# Sales
bash scripts/presale/deploy_presale.sh testnet
bash scripts/public/deploy_public_sale.sh testnet

# Distributor
bash scripts/distributor/deploy_distributor.sh testnet
```

### Post-Deployment Configuration (On-Chain)

Configure each contract as needed via admin functions:

- ATWOMemberNFT

  - `setBaseURI(string)` (optional)

- ATWOStaking

  - `setStableToken(address)`
  - `setMembershipPriceStable(uint256)`
  - `setTeamTreasury(bytes32 teamId, address treasury)`
  - `setMemberNft(bytes32 leagueId, bytes32 teamId, address nft)`
  - `setLeagueWindow(bytes32 leagueId, uint64 startTime, uint64 endTime)`

- ATWOVoting

  - `setTreasury(address)`
  - `setPricePerVote(uint256)`
  - `openQuestion(...)` / `closeQuestion(...)`

- ATWOOGPass

  - `setBaseURI(string)` (optional)

- ATWOOGPassSale

  - `setTokenAllowed(address token, bool allowed)`
  - `setPrice(address paymentToken, PassType passType, uint256 price)`
  - `setSupply(PassType passType, uint256 supply)`
  - `setStartTime(PassType passType, uint64 startTime)`

- ATWOPresale / ATWOPublicSale

  - Presale (ATWOPresale)
    - `pause()` / `unpause()`
    - `setTimes(uint64 start, uint64 end)`
    - `setHardCapAtwo(uint256)`
    - `setTokenAllowed(address token, bool allowed)`
    - `setTokenPrice(address token, uint256 pricePerATWO)`
    - `setTreasury(address treasury)`
  - Public Sale (ATWOPublicSale)
    - `pause()` / `unpause()`
    - `setStartTime(uint64 start)`
    - `setHardCapAtwo(uint256)`
    - `setTokenAllowed(address token, bool allowed)`
    - `setTokenPrice(address token, uint256 pricePerATWO)`
    - `seed(uint256 amountAtwo)`
    - `recover(address token, address to, uint256 amount)`

- ATWODistributor

  - Load Merkle roots or claim parameters as per contract interface

Roles and Pausables:

- For contracts with `PAUSER_ROLE`/`UNPAUSER_ROLE`/`PRICER_ROLE`/`ADMIN_ROLE`, grant roles to production operators as needed.
- Use `pause()`/`unpause()` appropriately before go-live.

### Verification and Validation

- Verify contracts on the appropriate explorer (Etherscan/BaseScan) using Foundry’s verification or external tools.
- Smoke tests post-deploy:
  - Membership mint and token URI reads
  - Staking stake/unstake within/outside windows
  - Voting price read and basic open/close question flow
  - OGPass sale: allow token, set price/supply/start, buy flow

### Parameters by Contract (Quick Reference)

- ATWOStaking

  - Requires: `ATWO` (staking token), stable token, `ATWOMemberNFT`, team treasuries, league windows
  - Key Views: `userStakeBalance(user, leagueId, teamId)`, `getTeamStats(leagueId, teamId)`

- ATWOVoting

  - Requires: treasury (if used), price per vote
  - Key Ops: open/close questions

- ATWOOGPassSale

  - Requires: `ATWOOGPass` address in `initialize`
  - Must set: allowed payment tokens, price per `PassType`, supply per `PassType`, start time per `PassType`

- Sales (Presale/Public)

  - Presale (ATWOPresale)
    - Requires: treasury address, time window (start/end), allowed tokens, price per token, hard cap (optional)
    
  - Public Sale (ATWOPublicSale)
    - Requires: ATWO token address in `initialize`, start time, allowed tokens, price per token, hard cap (optional), seeded ATWO balance

- ATWODistributor

  - Requires: distribution parameters (e.g., Merkle root)

### Deployment Checklist

Pre-Deployment

- [ ] `.env` configured with private key and RPC URL
- [ ] Parameters reviewed (URIs, prices, windows, treasuries)
- [ ] Deployer funded
- [ ] Admin/operator addresses prepared

Deployment

- [ ] Execute wrappers in order
- [ ] Record deployed addresses

Configuration

- [ ] Execute on-chain setters per above

Post-Deployment

- [ ] Assign roles to production operators
- [ ] Consider pausing contracts until go-live
- [ ] Verify on explorer
- [ ] Document final addresses and configuration

## Environment variables and RPC endpoints

Foundry loads `.env` automatically [[memory:8749822]]. Recommended keys:

| Key                    | Required | Example                                          |
| ---------------------- | -------- | ------------------------------------------------ |
| `DEPLOYER_PRIVATE_KEY` | Yes      | `0xabc...`                                       |
| `BASE_SEPOLIA_RPC_URL` | Yes      | `https://sepolia.base.org`                       |
| `BASE_MAINNET_RPC_URL` | Yes      | `https://mainnet.base.org`                       |
| `ETHERSCAN_API_KEY`    | Optional | `ABCDEFG...`                                     |

## Roles and permissions

Refer to each contract for role definitions (e.g., `ADMIN_ROLE`, `PAUSER_ROLE`, `UNPAUSER_ROLE`, `PRICER_ROLE`). Use the wrapper scripts for configuration where provided.

## Upgrade checklist (UUPS)

- All tests passing.
- Confirm proxy address and new implementation address.
- `_authorizeUpgrade` enforces `ADMIN_ROLE`.
- Use the `upgrade_*.sh` wrappers.

## Tests cheatsheet

- Run specific file:

```bash
forge test --match-path test/staking/Stake.t.sol -vvv
```

- Run specific test:

```bash
forge test -m testStake_Succeeds -vvv
```

- Coverage:

```bash
forge coverage
```
