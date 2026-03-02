#!/usr/bin/env bash
set -euo pipefail

##
## Vesting upgrade script
##
## Usage:
##   scripts/vesting/upgrade_vesting.sh <network>
##
## Networks:
##   baseSepolia | baseMainnet | ethMainnet | local
##

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
print_status() { echo -e "${BLUE}[INFO]${NC} $1"; }
print_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }

command -v forge >/dev/null 2>&1 || { print_error "forge not found. Install Foundry (foundryup)."; exit 1; }

if [[ -f .env ]]; then set -a; source .env; set +a; else print_warning ".env not found. Proceeding"; fi

NETWORK=${1:-}
[[ -n "$NETWORK" ]] || { print_error "Network must be specified (baseSepolia|baseMainnet|ethMainnet|local)"; exit 1; }

case "$NETWORK" in
  baseSepolia) RPC_URL="${BASE_SEPOLIA_RPC_URL:-}" ;;
  baseMainnet) RPC_URL="${BASE_MAINNET_RPC_URL:-}" ;;
  ethMainnet) RPC_URL="${ETH_MAINNET_RPC_URL:-}" ;;
  local)      RPC_URL="http://localhost:8545" ;;
  *) print_error "Unknown network: $NETWORK"; exit 1 ;;
esac

if [[ "$NETWORK" != "local" && -z "${RPC_URL:-}" ]]; then print_error "RPC URL not configured"; exit 1; fi
[[ -n "${DEPLOYER_PRIVATE_KEY:-}" ]] || { print_error "DEPLOYER_PRIVATE_KEY not set"; exit 1; }

print_status "=== Arena Two - Vesting Upgrade (UUPS) ==="
print_status "Network: $NETWORK"
print_status "RPC URL: ${RPC_URL:-<not configured>}"

read -p "Are you sure you want to proceed? (y/N): " -n 1 -r; echo
[[ $REPLY =~ ^[Yy]$ ]] || { print_status "Upgrade cancelled"; exit 0; }

print_status "Compiling contracts..."; forge build --force

# Gas args
get_current_gas_price() { local gas=$(cast gas-price --rpc-url "$RPC_URL" 2>/dev/null || echo "0"); cast to-unit "$gas" gwei 2>/dev/null || echo "0"; }
get_recommended_gas_price() { local cur="$1"; local buf="${2:-20}"; local rec=$(echo "$cur * (100 + $buf) / 100" | bc -l 2>/dev/null || echo "$cur"); printf "%.0f" "$rec"; }

GAS_ARGS=()
case "$NETWORK" in
  baseSepolia)
    cur=$(get_current_gas_price); GAS_PRICE_GWEI=$(get_recommended_gas_price "$cur" 30); GAS_WEI=$(cast to-wei $GAS_PRICE_GWEI gwei); GAS_ARGS=(--legacy --with-gas-price "$GAS_WEI");;
  baseMainnet)
    cur=$(get_current_gas_price); GAS_PRICE_GWEI=$(get_recommended_gas_price "$cur" 20); GAS_WEI=$(cast to-wei $GAS_PRICE_GWEI gwei); GAS_ARGS=(--legacy --with-gas-price "$GAS_WEI");;
  ethMainnet)
    if [[ -n "${ETH_GAS_PRICE_GWEI:-}" ]]; then GAS_WEI=$(cast to-wei $ETH_GAS_PRICE_GWEI gwei); GAS_ARGS=(--legacy --with-gas-price "$GAS_WEI"); fi ;;
  local) : ;;
esac

forge script script/vesting/UpgradeVesting.s.sol:UpgradeVesting \
  --rpc-url "$RPC_URL" \
  --broadcast ${GAS_ARGS[@]} -vvv

print_success "Vesting upgrade finished."


