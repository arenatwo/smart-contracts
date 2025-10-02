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


# Export deployment artifacts if operation was successful
echo
echo "[INFO] Exporting deployment artifacts..."
EXPORT_SCRIPT_PATH="${EXPORT_SCRIPT_PATH:-tools/export-deployments.js}"
if [[ -f "$EXPORT_SCRIPT_PATH" ]]; then
  node "$EXPORT_SCRIPT_PATH"
  echo -e "\033[0;32m[SUCCESS]\033[0m Deployment artifacts exported successfully!"
else
  echo -e "\033[1;33m[WARNING]\033[0m Export script not found at $EXPORT_SCRIPT_PATH, skipping artifact export"
fi

