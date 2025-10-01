# Arena Two Smart Contracts

Solidity contracts and a Foundry workspace for Arena Two: ERC20 token (ATWO), Membership NFT, Staking, Voting, OGPass NFT and Sale, Presale, Public Sale, and Distributor.

## Requirements

- Foundry (forge, cast, anvil). Install: https://book.getfoundry.sh/getting-started/installation
- A .env file with at least `DEPLOYER_PRIVATE_KEY` and network RPCs (e.g. `BSC_TESTNET_RPC_URL`, `BSC_MAINNET_RPC_URL`). Foundry auto-loads `.env` [[memory:8749822]].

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
# Example aliases (adjust for BNB Chain)
testnet = "${BSC_TESTNET_RPC_URL}"
mainnet = "${BSC_MAINNET_RPC_URL}"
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

## Environment variables and RPC endpoints

Foundry loads `.env` automatically [[memory:8749822]]. Recommended keys:

| Key                    | Required | Example                                          |
| ---------------------- | -------- | ------------------------------------------------ |
| `DEPLOYER_PRIVATE_KEY` | Yes      | `0xabc...`                                       |
| `BSC_TESTNET_RPC_URL`  | Yes      | `https://data-seed-prebsc-1-s1.binance.org:8545` |
| `BSC_MAINNET_RPC_URL`  | Yes      | `https://bsc-dataseed.binance.org`               |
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
