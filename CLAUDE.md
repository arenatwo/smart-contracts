# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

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

- `~/sandbox/arenatwo-web-app` — Arena Two web3 dapp on Vercel (`app.arenatwo.com`)
- `~/sandbox/firebase` — Firebase Cloud Functions backend
- `~/sandbox/web-app` — Arena Two main website on Vercel (`arenatwo.com`)
