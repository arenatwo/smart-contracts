# Arena Two Smart Contracts

Solidity contracts and a Foundry workspace for Arena Two: ERC20 token (ATWO), Membership NFT, Staking (UUPS upgradeable), and Voting (UUPS upgradeable).

## Requirements

- Foundry (forge, cast, anvil). Install: https://book.getfoundry.sh/getting-started/installation
- A .env file with at least `DEPLOYER_PRIVATE_KEY` and either `ETH_RPC_URL` or a network alias configured in `foundry.toml` under `[rpc_endpoints]`. Foundry auto-loads `.env` [[memory:8749822]].

## Project structure

- `src/contracts/`:
  - `ArenaTwo.sol`: ERC20 token with burn capability
  - `MembershipNFT.sol`: ERC721 membership token
  - `Staking.sol`: staking contract (UUPS); requires NFT and a league time window
  - `Voting.sol`: voting contract (UUPS); ATWO per-vote pricing, event-only tally
- `src/interfaces/`: shared interfaces, custom errors, and events
- `test/`: tests grouped by contract (`staking/`, `token/`, `membership/`, `voting/`)
- `script/`: per-contract Forge scripts in Solidity (`token/`, `membership/`, `staking/`, `voting/`)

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

6. Deploy (pick one):

- Foundry:

```bash
forge script script/token/DeployToken.s.sol:DeployToken --rpc-url sepolia --broadcast -vvv
```

- Wrapper:

```bash
bash scripts/token/deploy_token.sh sepolia
```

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

## Deployment & operations (Solidity scripts)

You can run scripts in two equivalent ways:

- Option A: Direct Foundry command
- Option B: Convenience shell wrapper in `scripts/` (adds validation, prompts, alias handling)

Notes:

- Foundry reads `DEPLOYER_PRIVATE_KEY` and `ETH_RPC_URL` from `.env` automatically [[memory:8749822]].
- Instead of `ETH_RPC_URL`, you can define aliases in `foundry.toml` `[rpc_endpoints]` and pass `--rpc-url <alias>` or the same alias to the `.sh` wrappers.

### Token (ArenaTwo)

- Deploy token
  - Option A (Foundry):
  ```bash
  forge script script/token/DeployToken.s.sol:DeployToken \
    --rpc-url testnet --broadcast -vvv
  # or rely on ETH_RPC_URL from .env (no --rpc-url)
  ```
  - Option B (wrapper):
  ```bash
  bash scripts/token/deploy_token.sh testnet
  # or omit alias to rely on ETH_RPC_URL from .env
  ```

### Membership NFT

- Deploy MembershipNFT (update BASE_URI in the script if needed)
  - Option A (Foundry):
  ```bash
  forge script script/membership/DeployMembership.s.sol:DeployMembership \
    --rpc-url testnet --broadcast -vvv
  ```
  - Option B (wrapper):
  ```bash
  bash scripts/membership/deploy_membership.sh testnet
  ```

### Staking (UUPS)

- Deploy Staking (implementation + proxy):

  - Option A (Foundry):

  ```bash
  forge script script/staking/DeployStaking.s.sol:DeployStaking \
    --rpc-url testnet --broadcast -vvv
  ```

  - Option B (wrapper):

  ```bash
  bash scripts/staking/deploy_staking.sh testnet
  ```

- Configure Staking (setStableToken / setMembershipPriceStable):

  - Edit constants in `script/staking/ConfigureStaking.s.sol`:
    - `STAKING_ADDRESS`
    - `DO_SET_STABLE_TOKEN`, `NEW_STABLE_TOKEN`
    - `DO_SET_MEMBERSHIP_PRICE`, `NEW_MEMBERSHIP_PRICE`
  - Option A (Foundry):

  ```bash
  forge script script/staking/ConfigureStaking.s.sol:ConfigureStaking \
    --rpc-url testnet --broadcast -vvv
  ```

  - Option B (wrapper):

  ```bash
  bash scripts/staking/configure_staking.sh testnet
  ```

- Upgrade Staking (UUPS):
  - Set `STAKING_PROXY` in `script/staking/UpgradeStaking.s.sol`
  - Option A (Foundry):
  ```bash
  forge script script/staking/UpgradeStaking.s.sol:UpgradeStaking \
    --rpc-url testnet --broadcast -vvv
  ```
  - Option B (wrapper):
  ```bash
  bash scripts/staking/upgrade_staking.sh testnet
  ```

### Voting (UUPS)

- Deploy Voting (implementation + proxy via ERC1967):

  - Option A (Foundry):

  ```bash
  forge script script/voting/DeployVoting.s.sol:DeployVoting \
    --rpc-url testnet --broadcast -vvv
  ```

  - Option B (wrapper):

  ```bash
  bash scripts/voting/deploy_voting.sh testnet
  ```

- Configure Voting (treasury / price per vote / open-close questions):

  - Edit constants in `script/voting/ConfigureVoting.s.sol`:
    - `VOTING_ADDRESS`
    - `DO_SET_TREASURY`, `NEW_TREASURY`
    - `DO_SET_PRICE`, `LEAGUE_ID`, `MATCH_ID`, `QUESTION_ID`, `NEW_PRICE_PER_VOTE`
    - `DO_OPEN_QUESTION`, `DO_CLOSE_QUESTION`
  - Option A (Foundry):

  ```bash
  forge script script/voting/ConfigureVoting.s.sol:ConfigureVoting \
    --rpc-url testnet --broadcast -vvv
  ```

  - Option B (wrapper):

  ```bash
  bash scripts/voting/configure_voting.sh testnet
  ```

- Upgrade Voting (UUPS):
  - Set `VOTING_PROXY` in `script/voting/UpgradeVoting.s.sol`
  - Option A (Foundry):
  ```bash
  forge script script/voting/UpgradeVoting.s.sol:UpgradeVoting \
    --rpc-url testnet --broadcast -vvv
  ```
  - Option B (wrapper):
  ```bash
  bash scripts/voting/upgrade_voting.sh testnet
  ```

The wrappers also support:

- `--dry-run` to print commands without executing
- `--force` to skip confirmation prompts

## Environment variables and RPC endpoints

- Foundry automatically loads `.env` when running scripts [[memory:8749822]]. Recommended keys:

| Key                    | Required          | Example                              | Notes                          |
| ---------------------- | ----------------- | ------------------------------------ | ------------------------------ |
| `DEPLOYER_PRIVATE_KEY` | Yes               | `0xabc...`                           | Deployer EOA private key       |
| `ETH_RPC_URL`          | Yes (if no alias) | `https://sepolia.infura.io/v3/<key>` | Used if no `--rpc-url <alias>` |
| `ETHERSCAN_API_KEY`    | Optional          | `ABCDEFG...`                         | For verification, if enabled   |

Aliases in `foundry.toml`:

```toml
[rpc_endpoints]
mainnet = "https://bsc-dataseed.binance.org"
testnet = "https://data-seed-prebsc-1-s1.binance.org:8545"
local   = "http://localhost:8545"
```

## Operations matrix (Foundry vs Wrapper)

| Operation         | Foundry                                                                                                     | Wrapper                                                |
| ----------------- | ----------------------------------------------------------------------------------------------------------- | ------------------------------------------------------ |
| Deploy token      | `forge script script/token/DeployToken.s.sol:DeployToken --rpc-url testnet --broadcast -vvv`                | `bash scripts/token/deploy_token.sh testnet`           |
| Deploy membership | `forge script script/membership/DeployMembership.s.sol:DeployMembership --rpc-url testnet --broadcast -vvv` | `bash scripts/membership/deploy_membership.sh testnet` |
| Deploy staking    | `forge script script/staking/DeployStaking.s.sol:DeployStaking --rpc-url testnet --broadcast -vvv`          | `bash scripts/staking/deploy_staking.sh testnet`       |
| Configure staking | `forge script script/staking/ConfigureStaking.s.sol:ConfigureStaking --rpc-url testnet --broadcast -vvv`    | `bash scripts/staking/configure_staking.sh testnet`    |
| Upgrade staking   | `forge script script/staking/UpgradeStaking.s.sol:UpgradeStaking --rpc-url testnet --broadcast -vvv`        | `bash scripts/staking/upgrade_staking.sh testnet`      |
| Deploy voting     | `forge script script/voting/DeployVoting.s.sol:DeployVoting --rpc-url testnet --broadcast -vvv`             | `bash scripts/voting/deploy_voting.sh testnet`         |
| Configure voting  | `forge script script/voting/ConfigureVoting.s.sol:ConfigureVoting --rpc-url testnet --broadcast -vvv`       | `bash scripts/voting/configure_voting.sh testnet`      |
| Upgrade voting    | `forge script script/voting/UpgradeVoting.s.sol:UpgradeVoting --rpc-url testnet --broadcast -vvv`           | `bash scripts/voting/upgrade_voting.sh testnet`        |

## Roles and permissions (Staking)

- `ADMIN_ROLE`: admin operations, upgrades.
- `PAUSER_ROLE`: can pause.
- `UNPAUSER_ROLE`: can unpause. Granted to admin at `initialize`.

Grant example (with `cast`):

```bash
cast send <stakingProxy> "grantRole(bytes32,address)" $(cast keccak "PAUSER_ROLE") <addr> --rpc-url <alias> --private-key $DEPLOYER_PRIVATE_KEY
```

## Roles and permissions (Voting)

- `ADMIN_ROLE`: admin operations, upgrades.
- `PAUSER_ROLE`: can pause.
- `UNPAUSER_ROLE`: can unpause.
- `PRICER_ROLE`: can set `pricePerVote` and open/close questions.

Grant example (with `cast`):

```bash
cast send <votingProxyOrAddress> "grantRole(bytes32,address)" $(cast keccak "PRICER_ROLE") <addr> --rpc-url <alias> --private-key $DEPLOYER_PRIVATE_KEY
```

## Upgrade checklist (UUPS)

- All tests passing and coverage reviewed.
- Confirm proxy address and new implementation.
- `onlyProxy` paths respected; `_authorizeUpgrade` enforces `ADMIN_ROLE`.
- Run upgrade via script using `upgradeToAndCall` with correct data.
- Consider a dry run: `bash scripts/staking/upgrade_staking.sh --dry-run testnet`.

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

## Deployed addresses

| Contract               | Network | Address |
| ---------------------- | ------- | ------- |
| ArenaTwo               | testnet | -       |
| MembershipNFT          | testnet | -       |
| Staking (proxy)        | testnet | -       |
| Voting (proxy or impl) | testnet | -       |
