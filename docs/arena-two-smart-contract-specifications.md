# Arena Two — Smart Contract Specifications

This document consolidates the specifications for all Arena Two smart contracts. It is intended to provide Hacken with a clear scope of work for audit. The focus is on contract features, roles, and invariants. Method-level detail is intentionally excluded.

---

## 1. $ATWO Token Contract

- **Standard:** BEP-20 (BNB Chain)
- **Total Supply:** 1,000,000,000 $ATWO minted at deployment
- **Vesting:** None
- **Burnable:** Holders can burn their own tokens
- **Security:** Based on OpenZeppelin libraries (ERC20, Burnable)

---

## 2. Membership NFT Contract

- **Standard:** ERC-721
- **Purpose:** Membership identity within the Arena Two ecosystem
- **Minting:** Controlled by admin (no public mint)
- **Transferability:** NFTs are transferable between users
- **Metadata:** TokenURI set at mint, immutable
- **Supply:** Dynamic, determined by admin issuance
- **Roles:**
  - `DEFAULT_ADMIN_ROLE` → multisig
  - `MINTER_ROLE` → admin accounts only
- **Security:** Based on OpenZeppelin ERC721 + AccessControl

---

## 3. Staking Contract

- **Standard:** UUPS upgradable contract
- **Network:** BNB Chain
- **Token Supported:** $ATWO
- **Core Features:**
  - Users must **purchase a Membership NFT** before participating in staking
  - Once NFT is owned, users can stake $ATWO for team alignment
  - Staked tokens remain locked in the contract
  - Unstake function available (simple in MVP)
- **Rewards:** Distributed off-chain via airdrops in Season 1
- **Treasury:** Team-specific wallets receive allocations through system logic
- **Roles:**
  - `DEFAULT_ADMIN_ROLE` → multisig
  - `PAUSER_ROLE` → pause/unpause staking functions
- **Security:** `AccessControlUpgradeable`, `ReentrancyGuardUpgradeable`, `PausableUpgradeable`
- **Future Extensions:** On-chain reward distribution (`claimRewards`) and governance hooks

---

## 4. Voting Contract

- **Standard:** UUPS upgradable contract
- **Network:** BNB Chain
- **Token Used:** $ATWO (must be liquid, not staked)
- **Voting Model:**
  - Votes tied to specific (league, match, question)
  - Users specify number of votes and question option
  - Contract computes price per vote and transfers tokens
- **Pricing Granularity:** Per question
- **Tallying:** Event-only
- **Sink Strategy:** 100% treasury wallet (manual burn/hold/airdrop at a later date)
- **Refund Incentive:** Marketing will suggest the possibility of vote refunds
- **Rules:**
  - No limits or caps (per transaction, per user, or per question)
  - Unlimited wallets, unlimited votes
  - Staked $ATWO cannot be used for voting
- **Roles:**
  - `DEFAULT_ADMIN_ROLE` → multisig
  - `PAUSER_ROLE` and `UNPAUSER_ROLE`
  - `PRICER_ROLE` → set price per vote and open/close questions
- **Events:** Detailed vote logs (league, match, question, voter, option, votes, ATWO spent)
- **Security:** `AccessControlUpgradeable`, `PausableUpgradeable`, `ReentrancyGuardUpgradeable`

---

## 5. Common Features Across Contracts

- **Upgradability:** UUPS pattern with multisig-controlled `_authorizeUpgrade`
- **Access Control:** Role-based, with `DEFAULT_ADMIN_ROLE` held by multisig
- **Events:** Rich event surface for monitoring and off-chain analytics
- **Security Dependencies:** OpenZeppelin contracts (ERC20, ERC721, AccessControl, Upgradeable modules)

---

## Executive Summary

Arena Two’s smart contracts are designed with modularity, upgradability, and transparency in mind. Key aspects:

- Token ($ATWO): BEP-20 fixed supply, burnable, role-based minting disabled by default
- Membership NFT: ERC-721 membership identity
- Staking: UUPS upgradable, requires Membership NFT, rewards off-chain at MVP
- Voting: UUPS upgradable, question-based pricing, tokens sink to treasury, no restrictions at launch

This document defines the scope of contracts to be audited by Hacken.
