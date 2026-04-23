# Audits

External security audits of the A Two Tech Limited smart contracts.

## Hacken — Smart Contract Code Review and Security Analysis

- **File:** [`Hacken_A_Two_Tech_Limited_SCA_2025-12-04.pdf`](./Hacken_A_Two_Tech_Limited_SCA_2025-12-04.pdf)
- **Customer of record (on report):** A Two Tech Limited
- **Auditor:** Hacken OÜ (Tallinn, Estonia)
- **Auditors of record:** Ataberk Yavuzer, Khrystyna Tkachuk (approved by Ivan Bondar)
- **Preliminary report:** 2025-11-24
- **Final report:** 2025-12-04 (reissued under A Two Tech Limited after the IP assignment from Arena Two – FZCO)
- **Canonical Hacken page:** https://hacken.io/audits/a-two-tech-limited/

### Scope

Solidity contracts under `src/contracts/` and `src/interfaces/`:

- `ATWO.sol` — ERC20 utility token
- `ATWODistributor.sol` — TGE claim distributor for presale
- `ATWOMemberNFT.sol` — ERC721 membership NFT
- `ATWOPresale.sol` — token presale
- `ATWOPublicSale.sol` — public sale with immediate distribution
- `ATWOStaking.sol` — staking with league windows + membership gating
- `ATWOVesting.sol` — linear vesting with cliff
- `ATWOVoting.sol` — ATWO-denominated pay-per-vote

Plus matching interfaces under `src/interfaces/`.

### Commit anchors

- **Initial (scope) commit:** `3d8f05b`
- **Remediation commit:** `ca89ed1`

Both commits are preserved in `main`'s history. The audit's "Repository" field on page 2 of the PDF references branch `hacken-2025-10-31`; that branch was tidied up after the audit closed, so prefer the commit-SHA URLs when navigating from the report.

### Findings summary

| Severity | Count | Status |
|---|---|---|
| Critical | 0 | — |
| High | 0 | — |
| Medium | 5 | 3 Fixed, 1 Mitigated, 1 Accepted |
| Low | 3 | 2 Fixed, 1 Partially Fixed/Accepted |
| Info | 5 | 5 Fixed |
| **Total** | **13** | **11 Resolved, 1 Mitigated, 1 Accepted** |

### Items remaining open (by design)

Readers should understand the trust model for two findings that were **not** remediated in code:

- **F-2025-14062 — Excessive Admin Control Over Critical Staking Parameters (Medium, Mitigated).** The `ADMIN_ROLE` on `ATWOStaking` can change `stableToken`, `membershipPriceStable`, `teamTreasury`, `memberNft`, and `leagueWindow` at any time without per-function timelocks. Mitigations: admin is a multi-sig wallet; a proxy-upgrade timelock is enforced via `ATWOUpgradeProxyTimelock`. Per-function timelocks were intentionally declined because these setters need to be callable in short succession for operational reasons.
- **F-2025-14071 — No On-Chain Vote Tallying (Medium, Accepted).** `ATWOVoting.vote()` emits events but does not maintain on-chain vote counts. Result tallying is authoritative off-chain (the project uses a dual on/off-chain model; off-chain is the source of truth).

A third item was partially accepted:

- **F-2025-14058 Finding 1 (Low, Accepted).** `ATWOVoting.treasury` is not set in `initialize()`; it must be configured via `setTreasury()` immediately after deployment. Until then, `vote()` reverts. Treated as a deployment-checklist item rather than a code fix.

### Platform note

The Hacken report header lists `Platform: BSC` because the audit was performed on branch `hacken-2025-10-31`, which predated the `rebrand/bnb-to-base` rebrand. The audited Solidity logic is byte-for-byte identical to what is now deployed on **Base mainnet** and **Base Sepolia** — only network metadata, docs, and mock log labels changed during the rebrand (no production contract source was modified post-remediation). See `git log ca89ed1..main -- src/contracts/` — empty.

### Report typo (FYI)

In finding F-2025-14073 the "Assets" field cites `src/contracts/ATWOVoting.sol`; the finding is actually about `src/contracts/ATWOVesting.sol` (it discusses `setSchedule()` and the `ATWOVesting` contract). The remediation in commit `ca89ed1` correctly updates `ATWOVesting.sol`. This typo carried over into the reissued (A Two Tech Limited) version of the report and is independent of the customer-name change.

### Deployment settings for reproduction

From `foundry.toml`:

- `solc = "0.8.22"`
- `optimizer = true`
- `optimizer_runs = 200`
- `via_ir = true`
