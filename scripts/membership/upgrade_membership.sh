#!/usr/bin/env bash
set -euo pipefail

##
## Membership upgrade script
##
## Usage:

## Networks:
##   ethMainnet  - Ethereum Mainnet
##   bscTestnet - BSC Testnet
##   bscMainnet - BSC Mainnet
##
##   scripts/membership/upgrade_membership.sh <network> <membership_proxy_address>
##
## Notes:
## - Private key: DEPLOYER_PRIVATE_KEY
## - RPC URLs: ETH_MAINNET_RPC_URL / BSC_TESTNET_RPC_URL / BSC_MAINNET_RPC_URL

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_status() { echo -e "${BLUE}[INFO]${NC} $1"; }
print_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }

if [[ $# -lt 2 ]]; then
  echo "Usage: $0 <network_alias> <membership_proxy_address> [--dry-run] [--force]"
  exit 1
fi

NETWORK="$1"; shift
PROXY_ADDR="$1"; shift
DRY_RUN=false
FORCE=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=true; shift ;;
    --force) FORCE=true; shift ;;
    *) print_error "Unknown arg: $1"; exit 1 ;;
  esac
done

if [[ -f .env ]]; then set -a; source .env; set +a; fi

case "$NETWORK" in
  testnet) RPC_URL="${BSC_TESTNET_RPC_URL:-}" ;;
  mainnet) RPC_URL="${BSC_MAINNET_RPC_URL:-}" ;;
  local)   RPC_URL="http://localhost:8545" ;;
  *) print_error "Unknown network: $NETWORK"; exit 1 ;;
esac

if [[ -z "$RPC_URL" ]]; then print_error "RPC URL missing for $NETWORK"; exit 1; fi
if [[ -z "${DEPLOYER_PRIVATE_KEY:-}" ]]; then print_error "DEPLOYER_PRIVATE_KEY missing"; exit 1; fi
if [[ "$NETWORK" != "local" && -z "${BSCSCAN_API_KEY:-}" ]]; then print_error "BSCSCAN_API_KEY missing"; exit 1; fi

print_status "Upgrading ATWOMemberNFT at $PROXY_ADDR on $NETWORK"

confirm() {
  print_warning "This will upgrade the ATWOMemberNFT proxy implementation."
  read -p "Proceed? (y/N): " -n 1 -r; echo
  [[ $REPLY =~ ^[Yy]$ ]] || { print_status "Aborted"; exit 0; }
}

if [[ "$FORCE" = false ]]; then confirm; fi

VERIFY_ARGS=()
if [[ "$NETWORK" != "local" ]]; then
  VERIFY_ARGS=(--verify --verifier etherscan --etherscan-api-key "$BSCSCAN_API_KEY")
else
  print_warning "Local network detected: verification disabled."
fi

if [[ "$DRY_RUN" = true ]]; then
  print_status "DRY RUN: forge script script/membership/UpgradeMembership.s.sol:UpgradeMembership --rpc-url $RPC_URL --broadcast ${VERIFY_ARGS[*]} --sig 'run(address)' $PROXY_ADDR -vvv"
else
  forge script script/membership/UpgradeMembership.s.sol:UpgradeMembership \
    --rpc-url "$RPC_URL" \
    --broadcast ${VERIFY_ARGS[@]} \
    --sig "run(address)" "$PROXY_ADDR" -vvv
fi

print_success "Upgrade finished."

# Export deployment artifacts if operation was successful
if [[ "$DRY_RUN" = false ]]; then
  echo
  print_status "Exporting deployment artifacts..."
  EXPORT_SCRIPT_PATH="${EXPORT_SCRIPT_PATH:-tools/export-deployments.js}"
  if [[ -f "$EXPORT_SCRIPT_PATH" ]]; then
    node "$EXPORT_SCRIPT_PATH"
    print_success "Deployment artifacts exported successfully!"
  else
    print_warning "Export script not found at $EXPORT_SCRIPT_PATH, skipping artifact export"
  fi
fi


