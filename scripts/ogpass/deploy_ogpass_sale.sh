#!/usr/bin/env bash
set -euo pipefail

# Usage: scripts/ogpass/deploy_ogpass_sale.sh <network> [--force]

NETWORK=${1:-}
[[ -n "$NETWORK" ]] || { echo "Usage: $0 <network>" >&2; exit 1; }

if [[ -f .env ]]; then set -a; source .env; set +a; fi

case "$NETWORK" in
  testnet) RPC_URL="${BSC_TESTNET_RPC_URL:-}" ; ;;
  mainnet) RPC_URL="${BSC_MAINNET_RPC_URL:-}" ; ;;
  *) echo "Unknown network: $NETWORK" >&2; exit 1 ;;
esac
[[ -n "$RPC_URL" && -n "${DEPLOYER_PRIVATE_KEY:-}" ]] || { echo "Missing RPC_URL or DEPLOYER_PRIVATE_KEY" >&2; exit 1; }

forge script script/ogpass/DeployOGPassSale.s.sol:DeployOGPassSale \
  --rpc-url "$RPC_URL" --broadcast --private-key "$DEPLOYER_PRIVATE_KEY" -vvv


