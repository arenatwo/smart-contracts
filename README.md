# Arena Two Smart Contracts

Solidity contracts and a Foundry workspace for Arena Two: ERC20 token (ATWO), Membership NFT, Staking, Voting, Presale, Public Sale, Vesting, and Distributor. Deployed on **Base** (mainnet and Sepolia testnet).

## Audits

Audited by **Hacken** (final report 2025-12-04). Summary and PDF: [`docs/audits/`](docs/audits/).

Findings: 0 Critical, 0 High, 5 Medium, 3 Low, 5 Info — 11 resolved, 1 mitigated, 1 accepted.

## Deployments

Canonical address lists live in [`deployments/addresses/`](deployments/addresses/):

| Contract | Base Mainnet (8453) | Base Sepolia (84532) |
|---|---|---|
| ATWO | [`0x499d...7B32`](https://basescan.org/address/0x499D35eBE6cEe9B2Ac35Fd003fcBbeeB9CFc7B32) | [`0x296e...8B88`](https://sepolia.basescan.org/address/0x296eF24ace986928Df0983085615e3Db9CDb8B88) |
| ATWOMemberNFT | [`0x233c...12EA`](https://basescan.org/address/0x233c503bba94eb70242759507a39c742f5de12ea) | [`0xafe6...8EF6`](https://sepolia.basescan.org/address/0xafe6370dfec13964e57c307722e7ec6520958ef6) |
| ATWOStaking | [`0x32fA...b7F2`](https://basescan.org/address/0x32fA969Be950AE9f6434F5676bEf7C898566b7F2) | [`0x102b...9A14`](https://sepolia.basescan.org/address/0x102bB7E3779FFe82A7fA01953ecA680Ebb7C9A14) |
| ATWOVoting | [`0xF095...f828`](https://basescan.org/address/0xF095417d80a623cd09d163afa99d70a7F4F5f828) | [`0x3F9f...454D`](https://sepolia.basescan.org/address/0x3F9f2D7A66ca15D763EEb25D699e976Cd817454D) |
| ATWOPresale | [`0xD34b...5F7E`](https://basescan.org/address/0xD34b39A6A7EFc0eC6a32A70CE52ad4a542555F7E) | [`0xf8b6...c618`](https://sepolia.basescan.org/address/0xf8b6c3F0A8a82D19E82362f5b2cbB3ceD074c618) |
| ATWOPublicSale | [`0xBE2a...6f1D`](https://basescan.org/address/0xBE2a8D116aEa5a320AeD39111E01722527fA6f1D) | [`0xdbe8...B44b`](https://sepolia.basescan.org/address/0xdbe876869D6a8CfeB39ecad3281171ce1b24B44b) |
| ATWOVesting | [`0xB231...A7AA`](https://basescan.org/address/0xB231e81acAF919189ecDd3D80Db353426841A7AA) | [`0x8404...cae4`](https://sepolia.basescan.org/address/0x8404E1b568637ca0d1d3803d9269c1dbe5f1cae4) |
| ATWODistributor | [`0x93B2...A686`](https://basescan.org/address/0x93B2a2816ACC26a873Bff50Ad62ff144ecb5A686) | [`0xb4eE...59E5`](https://sepolia.basescan.org/address/0xb4eEd3758e40366a8146dA0FF6b7406d74c359E5) |

All contracts except `ATWO` are UUPS-upgradeable proxies; the addresses above are the **proxy** addresses. Implementation addresses are in the Foundry `broadcast/` logs.

## License

MIT. See [`LICENSE`](LICENSE).

## Requirements

- Foundry (forge, cast, anvil). Install: https://book.getfoundry.sh/getting-started/installation
- A .env file with at least `DEPLOYER_PRIVATE_KEY` and network RPCs (e.g. `TESTNET_RPC_URL`, `MAINNET_RPC_URL`). Foundry auto-loads `.env` [[memory:8749822]].

## Project structure

- `src/contracts/`:
  - `ATWO.sol`: ERC20 token with burn capability
  - `ATWOMemberNFT.sol`: ERC721 membership token (UUPS)
  - `ATWOStaking.sol`: staking contract (UUPS); requires member NFT and league window
  - `ATWOVoting.sol`: voting contract (UUPS); ATWO per-vote pricing, event-only tally
  - `ATWOPresale.sol`: Token presale (UUPS)
  - `ATWOPublicSale.sol`: Token public sale (UUPS)
  - `ATWODistributor.sol`: Token distributor/claimer (UUPS)
- `src/interfaces/`: shared interfaces, custom errors, and events
- `test/`: tests grouped by contract (`staking/`, `token/`, `membership/`, `voting/`)
- `script/`: per-contract Forge scripts in Solidity (`token/`, `membership/`, `staking/`, `voting/`)
- `scripts/`: shell wrappers to deploy/upgrade/manage each contract (token, membership, staking, voting, presale, public, distributor)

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
cp .env.example .env  # if available, otherwise create one with DEPLOYER_PRIVATE_KEY and RPC URLs
```

4. (Optional) Add RPC aliases to `foundry.toml`

```toml
[rpc_endpoints]
# Example aliases (adjust for your target chain)
testnet = "${TESTNET_RPC_URL}"
mainnet = "${MAINNET_RPC_URL}"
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
TESTNET_RPC_URL=https://sepolia.base.org
MAINNET_RPC_URL=https://mainnet.base.org
ETHERSCAN_API_KEY=...
```

Wallet prep:

- Ensure the deployer has sufficient funds on the target network.

### Deployment Order

1. Token (ATWO)
2. Membership NFT (ATWOMemberNFT)
3. Staking (ATWOStaking)
4. Voting (ATWOVoting)
5. Presale (ATWOPresale)
6. Public Sale (ATWOPublicSale)
7. Distributor (ATWODistributor)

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

- Verify contracts on the appropriate explorer (Etherscan/BaseScan) using Foundry's verification or external tools.
- Smoke tests post-deploy:
  - Membership mint and token URI reads
  - Staking stake/unstake within/outside windows
  - Voting price read and basic open/close question flow

### Parameters by Contract (Quick Reference)

- ATWOStaking

  - Requires: `ATWO` (staking token), stable token, `ATWOMemberNFT`, team treasuries, league windows
  - Key Views: `userStakeBalance(user, leagueId, teamId)`, `getTeamStats(leagueId, teamId)`

- ATWOVoting

  - Requires: treasury (if used), price per vote
  - Key Ops: open/close questions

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

| Key                    | Required | Example                    |
| ---------------------- | -------- | -------------------------- |
| `DEPLOYER_PRIVATE_KEY` | Yes      | `0xabc...`                 |
| `BASE_MAINNET_RPC_URL` | Yes      | `https://mainnet.base.org` |
| `BASE_TESTNET_RPC_URL` | Yes      | `https://sepolia.base.org` |
| `ETHERSCAN_API_KEY`    | Optional | `ABCDEFG...`               |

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
