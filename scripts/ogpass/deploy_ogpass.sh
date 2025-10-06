#!/usr/bin/env bash
set -euo pipefail

##
## OG Pass deployment script
##
## Usage:
##   scripts/ogpass/deploy_ogpass.sh <network> <action>
##
## Actions:
##   rarity     - Deploy OG Pass Rarity contracts (Rookie & Pro)
##   simple     - Deploy OG Pass Simple contract (Champion)
##   sale       - Deploy OG Pass Sale contract
##
## Notes:
## - Private key: DEPLOYER_PRIVATE_KEY
## - RPC URLs: BSC_TESTNET_RPC_URL / BSC_MAINNET_RPC_URL

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_status() { echo -e "${BLUE}[INFO]${NC} $1"; }
print_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }

NETWORK=${1:-}
ACTION=${2:-}
[[ -n "$NETWORK" && -n "$ACTION" ]] || { 
  echo "Usage: $0 <network> <action>" >&2
  echo "Actions: rarity, simple, sale" >&2
  exit 1
}

if [[ -f .env ]]; then set -a; source .env; set +a; fi

case "$NETWORK" in
  testnet) RPC_URL="${BSC_TESTNET_RPC_URL:-}" ; ;;
  mainnet) RPC_URL="${BSC_MAINNET_RPC_URL:-}" ; ;;
  *) echo "Unknown network: $NETWORK" >&2; exit 1 ;;
esac
[[ -n "$RPC_URL" && -n "${DEPLOYER_PRIVATE_KEY:-}" ]] || { echo "Missing RPC_URL or DEPLOYER_PRIVATE_KEY" >&2; exit 1; }

run_script() {
  local script_name="$1"
  local description="$2"
  print_status "$description"
  forge script "$script_name" --rpc-url "$RPC_URL" --broadcast --private-key "$DEPLOYER_PRIVATE_KEY" -vvv
  print_success "$description completed"
}

case "$ACTION" in
  rarity)
    run_script "script/ogpass/DeployOGPassRarity.s.sol:DeployOGPassRarity" "Deploying OG Pass Rarity contracts"
    ;;
  simple)
    run_script "script/ogpass/DeployOGPassSimple.s.sol:DeployOGPassSimple" "Deploying OG Pass Simple contract"
    ;;
  sale)
    run_script "script/ogpass/DeployOGPassSale.s.sol:DeployOGPassSale" "Deploying OG Pass Sale contract"
    ;;
  *)
    print_error "Unknown action: $ACTION"
    echo "Actions: rarity, simple, sale" >&2
    exit 1
    ;;
esac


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

