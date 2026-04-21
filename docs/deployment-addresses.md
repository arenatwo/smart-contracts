# Deployment Addresses

All contract deployment addresses across Ethereum, BNB Chain (BSC), and Base.
Source of truth: `Contracts Status.xlsx` cross-referenced with `script/NetworkAddresses.sol`.

---

## Ethereum (Chain ID: 1 / Sepolia: 11155111)

OG Pass NFT contracts only. Not managed by `NetworkAddresses.sol`.

| Contract | File | Testnet | Mainnet | Status |
|---|---|---|---|---|
| OG Rookie Pass | ATWOOGPassRarity.sol | `0x8c0777768ceB6e9f3Fc4504034703020CcdD144C` | `0xDAafB1E51517920CF42dA549F83A190a8F6A194B` | Deployed & Verified |
| OG Pro Pass | ATWOOGPassRarity.sol | `0x78B31D6676249d7514f1EE0595cAc688e0b9C635` | `0x20181e8e16b0a51B0d382128B4C04Ffce5BF7d0C` | Deployed & Verified |
| OG Champion Pass | ATWOOGPassSimple.sol | `0xdF572Acf9099054246E2E1d421F6b228ac1c69d4` | `0x29915eDaDd3358c0C21834ee818709e9c77F3A94` | Deployed & Verified |
| OG Pass Sale | ATWOOGPassSale.sol | `0xfde75179cd0b2999f81989e3f38a21c32ba59b7f` | `0x61BcC978729FFB885c3a957af6CBEaBB237e9aEE` | Deployed & Verified |

---

## Base (Chain ID: 8453 / Sepolia: 84532) — Primary Chain

All token utility contracts. Managed by `NetworkAddresses.sol`.

| Contract | File | Testnet (84532) | Mainnet (8453) | Status |
|---|---|---|---|---|
| Arena Two Token | ATWO.sol | `0x296eF24ace986928Df0983085615e3Db9CDb8B88` | `0x499D35eBE6cEe9B2Ac35Fd003fcBbeeB9CFc7B32` | Deployed & Verified |
| Presale | ATWOPresale.sol | `0xf8b6c3F0A8a82D19E82362f5b2cbB3ceD074c618` | `0xD34b39A6A7EFc0eC6a32A70CE52ad4A542555F7E` | Deployed & Verified |
| Distributor | ATWODistributor.sol | `0xb4eEd3758e40366a8146dA0FF6b7406d74c359E5` | `0x93B2a2816ACC26a873Bff50Ad62ff144ecb5A686` | Deployed & Verified |
| Public Sale | ATWOPublicSale.sol | `0xdbe876869D6a8CfeB39ecad3281171ce1b24B44b` | `0xBE2a8D116aEa5a320AeD39111E01722527fA6f1D` | Deployed & Verified |
| Vesting | ATWOVesting.sol | `0x8404E1b568637ca0D1d3803d9269c1DbE5f1caE4` | `0xB231e81acAF919189eCDd3D80dB353426841A7AA` | Deployed & Verified |
| Staking | ATWOStaking.sol | `0x102bB7E3779FFe82A7fA01953ecA680Ebb7C9A14` | `0x32fA969Be950AE9f6434F5676bEf7C898566b7F2` | Deployed & Verified |
| Voting | ATWOVoting.sol | `0x3F9f2D7A66ca15D763EEb25D699e976Cd817454D` | `0xF095417d80a623cd09d163afa99d70a7F4F5f828` | Deployed & Verified |

---

## BNB Chain / BSC (Chain ID: 56 / Testnet: 97) — Legacy

Token utility contracts (legacy deployments). Managed by `NetworkAddresses.sol`.
Public Sale and Vesting were never deployed to BSC mainnet.

| Contract | File | Testnet (97) | Mainnet (56) | Status |
|---|---|---|---|---|
| Arena Two Token | ATWO.sol | `0xc96F9FdBA20b9689C90A46bdc1161d75f9D4fe6A` | `0x499D35eBE6cEe9B2Ac35Fd003fcBbeeB9CFc7B32` | Deployed & Verified |
| Presale | ATWOPresale.sol | `0x9b702f2155A8699a136e1D196628213a56a26D57` | `0x20181e8e16b0a51B0d382128B4C04Ffce5BF7d0C` | Deployed & Verified |
| Distributor | ATWODistributor.sol | `0x7Ba0476DCb28b22f586AfAbb14f18BE8E9fA75Db` | `0x9D3d1358Acb2B6dC0df5e5f6a4F03FDE4983d021` | Deployed & Verified |
| Public Sale | ATWOPublicSale.sol | `0xf2276138A374369c3Ea23b5CE4C4eF9B78ae8e48` | — | Testnet only |
| Vesting | ATWOVesting.sol | `0xfCa407605B2b14526Fd8Fc4302AF616309a7A3aD` | — | Testnet only |
| Staking | ATWOStaking.sol | `0xB16E1aE9af6Cc69e62F9f7F33eDe9efec60B5C77` | `0x88cB14B2c20aDd43AF3e1C14c28a5A605D0FB8f1` | Deployed & Verified |
| Voting | ATWOVoting.sol | `0x8eD81fbfC87cD0e5DdF1f1412422a345BDc142be` | `0xb17d4E30f3869128c9B163419f5b91d4004d1D0A` | Deployed & Verified |

---

## Wallets

### Treasury

| Wallet | Address | Usage |
|---|---|---|
| ETH Team Treasury | `0xF66D5276bDc188c9866868fCade9b02b6e23Ee7b` | OG Pass Sale proceeds |
| Token Multisig (2/2) | `0x62bE9a48Cfb205F5dfC52A6A280Fd2CCB6C1A0C8` | Token admin, contract ownership |
| Team Treasury Multisig (1/1) | `0x3D7411fA933281D4AeBD786BDcb5E5532D813d02` | Public Sale, Presale, Voting proceeds |

### Signers

| Role | Address | Note |
|---|---|---|
| Primary | `0x03A8d23C40d67464e10Bb190ddfDBA976Aa25926` | Ledger (Eric) |
| Secondary | `0x0685bb3e835d4E1836C5411ef0D82009CD588AbC` | Ledger (Pablo) |
| Deployer | `0xbed4Bf65827423887afCcD1aa5415D3a4105705b` | Hot wallet (shared key) |

---

## Notes

- The **ATWO token** has the same mainnet address (`0x499D35...7B32`) on both BSC and Base.
- **OG Pass NFTs** live exclusively on Ethereum and are not part of the BNB-to-Base migration.
- **Base is the primary chain** for all token utilities (staking, voting, presale, public sale, vesting, claims).
- BSC chain IDs remain in `NetworkAddresses.sol` and deploy scripts for backward compatibility.
- All addresses verified against `Contracts Status.xlsx` and `script/NetworkAddresses.sol` as of March 2026.
