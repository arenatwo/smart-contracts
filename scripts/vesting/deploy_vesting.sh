#!/usr/bin/env bash
set -euo pipefail

##
## Vesting deployment script
##
## Usage:
##   scripts/vesting/deploy_vesting.sh <network>
##
## Networks:
##   baseSepolia | baseMainnet | ethMainnet | local
##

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

show_help() {
  echo "Usage: $0 [OPTIONS] [NETWORK_ALIAS]"
  echo
  echo "Options:"
  echo "  -h, --help      Show this help"
  echo "  -d, --dry-run   Print commands without executing"
  echo "  -f, --force     Skip confirmation"
  echo
  echo "Environment Variables:"
  echo "  ETH_GAS_PRICE_GWEI    - Fixed gas price for Ethereum (overrides EIP-1559)"
  echo "  BASE_GAS_PRICE_GWEI    - Fixed gas price for Base networks"
  echo "  ETH_GAS_LIMIT         - Custom gas limit for Ethereum"
  echo "  GAS_PRICE_GWEI        - Legacy gas price for Base (fallback)"
}

command -v forge >/dev/null 2>&1 || { print_error "forge not found. Install Foundry (foundryup)."; exit 1; }

if [[ -f .env ]]; then set -a; source .env; set +a; else print_warning ".env not found. Proceeding"; fi

DRY_RUN=false
FORCE=false
NETWORK=""

while [[ $# -gt 0 ]]; do
  case "$1" in
    -h|--help) show_help; exit 0 ;;
    -d|--dry-run) DRY_RUN=true; shift ;;
    -f|--force) FORCE=true; shift ;;
    *) if [[ -z "$NETWORK" ]]; then NETWORK="$1"; shift; else print_error "Unknown arg: $1"; show_help; exit 1; fi ;;
  esac
done

if [[ -z "$NETWORK" ]]; then print_error "Network must be specified (baseSepolia|baseMainnet|ethMainnet|local)"; show_help; exit 1; fi

RPC_URL=""
case "$NETWORK" in
  baseSepolia) RPC_URL="${BASE_SEPOLIA_RPC_URL:-}" ;;
  baseMainnet) RPC_URL="${BASE_MAINNET_RPC_URL:-}" ;;
  ethMainnet) RPC_URL="${ETH_MAINNET_RPC_URL:-}" ;;
  local)      RPC_URL="http://localhost:8545" ;;
  *) print_error "Unknown network: \"$NETWORK\""; exit 1 ;;
esac

if [[ "$NETWORK" != "local" && -z "$RPC_URL" ]]; then
  print_error "RPC URL not configured for $NETWORK"; exit 1
fi

if [[ "$DRY_RUN" = false ]]; then
  [[ -n "${DEPLOYER_PRIVATE_KEY:-}" ]] || { print_error "DEPLOYER_PRIVATE_KEY is not set"; exit 1; }
  if [[ "$NETWORK" != "local" ]]; then
    case "$NETWORK" in
      baseSepolia|baseMainnet)
        [[ -n "${BASESCAN_API_KEY:-}" ]] || { print_error "BASESCAN_API_KEY is not set"; exit 1; } ;;
      ethMainnet)
        [[ -n "${ETHERSCAN_API_KEY:-}" ]] || { print_warning "ETHERSCAN_API_KEY not set: verification will be skipped"; } ;;
    esac
  fi
fi

print_status "=== Arena Two - Vesting Deployment (UUPS) ==="
print_status "Network: \"${NETWORK} \""
print_status "RPC URL: \"${RPC_URL:-<not configured>}\""
echo

confirm_action() {
  echo
  print_warning "This will deploy the Vesting implementation and proxy."
  print_warning "Ensure correct token address on NetworkAddresses and sufficient gas."
  echo
  read -p "Are you sure you want to proceed? (y/N): " -n 1 -r; echo
  if [[ ! $REPLY =~ ^[Yy]$ ]]; then print_status "Deployment cancelled"; exit 0; fi
}

if [[ "$FORCE" = false ]]; then confirm_action; fi

print_status "Compiling contracts..."; forge build --force

VERIFY_ARGS=()
if [[ "$NETWORK" != "local" ]]; then
  case "$NETWORK" in
    baseSepolia|baseMainnet)
      VERIFY_ARGS=(--verify --verifier etherscan --etherscan-api-key "$BASESCAN_API_KEY") ;;
    ethMainnet)
      if [[ -n "${ETHERSCAN_API_KEY:-}" ]]; then VERIFY_ARGS=(--verify --verifier etherscan --etherscan-api-key "$ETHERSCAN_API_KEY"); fi ;;
  esac
fi

get_current_gas_price() { local gas=$(cast gas-price --rpc-url "$RPC_URL" 2>/dev/null || echo "0"); cast to-unit "$gas" gwei 2>/dev/null || echo "0"; }
get_recommended_gas_price() { local cur="$1"; local buf="${2:-20}"; local rec=$(echo "$cur * (100 + $buf) / 100" | bc -l 2>/dev/null || echo "$cur"); printf "%.0f" "$rec"; }

GAS_ARGS=()
case "$NETWORK" in
  baseSepolia)
    if [[ -n "${BASE_GAS_PRICE_GWEI:-}" ]]; then GAS_PRICE_GWEI="$BASE_GAS_PRICE_GWEI"; else cur=$(get_current_gas_price); GAS_PRICE_GWEI=$(get_recommended_gas_price "$cur" 30); fi
    GAS_WEI=$(cast to-wei $GAS_PRICE_GWEI gwei); GAS_ARGS=(--legacy --with-gas-price "$GAS_WEI");;
  baseMainnet)
    if [[ -n "${BASE_GAS_PRICE_GWEI:-}" ]]; then GAS_PRICE_GWEI="$BASE_GAS_PRICE_GWEI"; else cur=$(get_current_gas_price); GAS_PRICE_GWEI=$(get_recommended_gas_price "$cur" 20); fi
    GAS_WEI=$(cast to-wei $GAS_PRICE_GWEI gwei); GAS_ARGS=(--legacy --with-gas-price "$GAS_WEI");;
  ethMainnet)
    if [[ -n "${ETH_GAS_PRICE_GWEI:-}" ]]; then GAS_WEI=$(cast to-wei $ETH_GAS_PRICE_GWEI gwei); GAS_ARGS=(--legacy --with-gas-price "$GAS_WEI"); else if [[ -n "${ETH_GAS_LIMIT:-}" ]]; then GAS_ARGS=(--gas-limit "$ETH_GAS_LIMIT"); fi; fi ;;
  local) : ;;
esac

if [[ "$DRY_RUN" = true ]]; then
  print_status "DRY RUN: forge script script/vesting/DeployVesting.s.sol:DeployVesting --rpc-url \"$RPC_URL\" --broadcast ${GAS_ARGS[*]} ${VERIFY_ARGS[*]} -vvv"
else
  forge script script/vesting/DeployVesting.s.sol:DeployVesting \
    --rpc-url "$RPC_URL" \
    --broadcast ${GAS_ARGS[@]} ${VERIFY_ARGS[@]} -vvv
fi

print_success "Vesting deployment finished."

if [[ "$DRY_RUN" = false ]]; then
  echo; print_status "Exporting deployment artifacts..."
  EXPORT_SCRIPT_PATH="${EXPORT_SCRIPT_PATH:-tools/export-deployments.js}"
  if [[ -f "$EXPORT_SCRIPT_PATH" ]]; then node "$EXPORT_SCRIPT_PATH" && print_success "Exported"; else print_warning "Export script not found, skipping"; fi
fi


