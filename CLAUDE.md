# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## See also

A central hub for Arena Two context lives at `~/sandbox/arenatwo/`. Start there when you need cross-repo context:

- `~/sandbox/arenatwo/PROJECT_CONTEXT.md` — legal entities, audit status, partnerships, related codebases.
- `~/sandbox/arenatwo/PLAN.md` — open project-wide TODOs (incl. post-release hardening for this repo).
- `~/sandbox/arenatwo/REPOSITORIES.md` — full index of the 15-repo Arena Two org.
- `~/sandbox/arenatwo/TOKEN_FACTS.md` — canonical $ATWO facts (contract, supply, pricing, team, socials) — read this before filling any exchange listing form or quoting a number externally.
- `~/sandbox/arenatwo/LISTING_PIPELINE.md` — operational status of MEXC / CMC / CoinGecko / BaseScan / OKX / BingX listing tracks.
- `~/sandbox/arenatwo/TOKEN_LOGO_ASSETS.md` — logo URLs and sizes for CMC / CG / TrustWallet / MEXC / BaseScan / Uniswap.
- `~/sandbox/arenatwo/WEB_APP_FIXES.md` — tracked fixes for the web-app repo (dead Discord invite, stale whitepaper roadmap, social handle inconsistencies).

## Architecture

**Solidity smart contracts** for the Arena Two platform. Deployed on Base mainnet and Base Sepolia testnet. Includes staking, voting, member NFTs, and public sale contracts.

## Deployment Rules

**CRITICAL: Never deploy contracts or merge to main without explicit user approval.**

- Smart contract deployments are **irreversible** — once deployed, the code is permanent on-chain.
- Always test on Base Sepolia testnet first and get user approval before any mainnet deployment.
- Review all contract changes with extra care — bugs can result in permanent loss of funds.
- Work on feature branches. Only merge to main when approved.
- Never execute transactions (transfers, admin calls, upgrades) without explicit approval.

## Related Repositories

Part of the Arena Two ecosystem. Other components (web dapp at `app.arenatwo.com`, marketing site at `arenatwo.com`, Firebase Cloud Functions backend) live in separate repositories.
