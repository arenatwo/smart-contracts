#!/usr/bin/env bash
set -euo pipefail

##
## Vesting management wrapper
##
## Usage:
##   scripts/vesting/manage_vesting.sh <network> <action>
##
## Networks:
##   bsc_testnet  - BSC Testnet
##   bsc          - BSC Mainnet
##   base_testnet - Base Sepolia Testnet
##   base         - Base Mainnet
##   local
##
## Actions:
##   set-schedule-batch
##

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
print_status() { echo -e "${BLUE}[INFO]${NC} $1"; }
print_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }

if [[ -f .env ]]; then set -a; source .env; set +a; fi

NETWORK=${1:-}
ACTION=${2:-}
[[ -n "$NETWORK" && -n "$ACTION" ]] || { echo "Usage: $0 <network> <action>" >&2; exit 1; }

case "$NETWORK" in
  bsc_testnet)      RPC_URL="${BSC_TESTNET_RPC_URL:-}" ;;
  bsc)      RPC_URL="${BSC_MAINNET_RPC_URL:-}" ;;
  base_testnet) RPC_URL="${BASE_TESTNET_RPC_URL:-}" ;;
  base)         RPC_URL="${BASE_MAINNET_RPC_URL:-}" ;;
  local)        RPC_URL="http://localhost:8545" ;;
  *) echo "Unknown network: $NETWORK" >&2; exit 1 ;;
esac

[[ -n "${RPC_URL:-}" ]] || { echo "Missing RPC URL for $NETWORK" >&2; exit 1; }
[[ -n "${DEPLOYER_PRIVATE_KEY:-}" ]] || { echo "DEPLOYER_PRIVATE_KEY not set" >&2; exit 1; }

get_current_gas_price() { local gas=$(cast gas-price --rpc-url "$RPC_URL" 2>/dev/null || echo "0"); cast to-unit "$gas" gwei 2>/dev/null || echo "0"; }
get_recommended_gas_price() { local cur="$1"; local buf="${2:-20}"; local rec=$(echo "$cur * (100 + $buf) / 100" | bc -l 2>/dev/null || echo "$cur"); printf "%.0f" "$rec"; }

TX_ARGS=()
case "$NETWORK" in
  bsc_testnet) cur=$(get_current_gas_price); GAS_GWEI=$(get_recommended_gas_price "$cur" 30); TX_ARGS+=(--legacy --gas-price $(cast to-wei "$GAS_GWEI" gwei));;
  bsc) cur=$(get_current_gas_price); GAS_GWEI=$(get_recommended_gas_price "$cur" 20); TX_ARGS+=(--legacy --gas-price $(cast to-wei "$GAS_GWEI" gwei));;
  base_testnet) print_status "Using EIP-1559 transactions for Base Sepolia testnet";;
  base) print_status "Using EIP-1559 transactions for Base mainnet";;
  local) : ;;
esac

DEPLOYER_ADDR=$(cast wallet address --private-key "$DEPLOYER_PRIVATE_KEY")

run_script() {
  local script_path="$1"; shift
  forge script "$script_path" \
    --rpc-url "$RPC_URL" \
    --broadcast \
    --private-key "$DEPLOYER_PRIVATE_KEY" \
    ${TX_ARGS[@]} -vvv | cat
}

case "$ACTION" in
  set-schedule-batch)
    print_status "Setting vesting schedules (batch) via script/vesting/SetScheduleBatch.s.sol"
    run_script script/vesting/SetScheduleBatch.s.sol:SetScheduleBatch
    ;;
  *) echo "Unknown action: $ACTION" >&2; exit 1 ;;
esac


