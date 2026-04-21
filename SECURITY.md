# Security Policy

## Reporting a Vulnerability

If you believe you have found a security vulnerability in the Arena Two smart contracts, please report it privately. Do **not** open a public GitHub issue.

**Email:** `security@arenatwo.com`

Please include, where possible:

- A description of the issue and its impact.
- A minimal reproduction or proof-of-concept.
- The contract address, network, and commit/branch you tested against.
- Your preferred contact address for follow-up.

We will acknowledge receipt within 72 hours and aim to provide an initial assessment within 7 days.

## Scope

In scope for security reports:

- Solidity source under `src/contracts/` on the `main` branch of this repository.
- The deployed contracts listed in `deployments/addresses/base.json` (Base mainnet) and `deployments/addresses/base_testnet.json` (Base Sepolia).

Out of scope for this repository (but may be reported through the same channel if severe):

- The Arena Two web dapp (`app.arenatwo.com`).
- The Arena Two marketing site (`arenatwo.com`).
- The Firebase backend and any off-chain indexing services.
- Third-party dependencies at versions pinned by this repo (OpenZeppelin, Chainlink, etc.) — please report those upstream.

## Audits

This codebase has been audited by Hacken. The report is in [`docs/audits/`](docs/audits/).

## Safe Harbor

We commit to not pursuing legal action against researchers who:

- Make a good-faith effort to avoid privacy violations, destruction of data, and interruption or degradation of our services.
- Report vulnerabilities privately via the channel above and give us reasonable time to investigate and remediate before public disclosure.
- Do not exploit a vulnerability beyond the minimum necessary to demonstrate it.

## Bug Bounty

At this time there is no formal paid bug bounty program. This may change; please still report issues through the channel above.
