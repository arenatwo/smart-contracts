#!/usr/bin/env bash
set -euo pipefail

##
## Voting management wrapper
##
## Usage:

## Networks:
##   ethMainnet - Ethereum Mainnet
##   baseSepolia - Base Sepolia
##   baseMainnet - Base Mainnet
##
##   scripts/voting/manage_voting.sh <network> <action>
##
## Actions:
##   open
##   close
##   set-price
##   set-options
##
## Notes:
## - Private key: DEPLOYER_PRIVATE_KEY
## - RPC URLs: ETH_MAINNET_RPC_URL / BASE_SEPOLIA_RPC_URL / BASE_MAINNET_RPC_URL
## - Gas settings: EIP-1559 for Ethereum, EIP-1559 for Base
## - Base gas price: 3 gwei (mainnet), 10 gwei (testnet) - override with GAS_PRICE_GWEI
## - Ethereum gas: Auto EIP-1559 or manual with ETH_GAS_PRICE_GWEI
## - Optional: Set ETH_GAS_LIMIT for custom gas limit on Ethereum
## - Optional: Set ETH_GAS_PRICE_GWEI for fixed gas price on Ethereum (overrides EIP-1559)

# Colors (match deploy/upgrade style)
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_status() { echo -e "${BLUE}[INFO]${NC} $1"; }
print_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }

# Load .env if present (align with deploy/upgrade scripts)
if [[ -f .env ]]; then
  set -a; source .env; set +a
fi

NETWORK=${1:-}
ACTION=${2:-}

if [[ -z "$NETWORK" || -z "$ACTION" ]]; then
  echo "Usage: $0 <network> <action>" >&2
  exit 1
fi

# Resolve RPC and tx type
case "$NETWORK" in
  testnet)
    RPC_URL="${BASE_SEPOLIA_RPC_URL:-}" ; ;;
  mainnet)
    RPC_URL="${BASE_MAINNET_RPC_URL:-}" ; ;;
  *)
    echo "Unknown network: $NETWORK" >&2; exit 1 ;;
esac

if [[ -z "$RPC_URL" ]]; then
  echo "Missing RPC URL for $NETWORK" >&2; exit 1
fi

if [[ -z "${DEPLOYER_PRIVATE_KEY:-}" ]]; then
  echo "DEPLOYER_PRIVATE_KEY not set" >&2; exit 1
fi

# Function to get current gas price
get_current_gas_price() {
    local rpc_url="$1"
    local gas_price_wei=$(cast gas-price --rpc-url "$rpc_url" 2>/dev/null || echo "0")
    local gas_price_gwei=$(cast to-unit "$gas_price_wei" gwei 2>/dev/null || echo "0")
    echo "$gas_price_gwei"
}

# Function to get recommended gas price with buffer
get_recommended_gas_price() {
    local current_price="$1"
    local buffer_percent="${2:-20}"  # 20% buffer by default
    local recommended=$(echo "$current_price * (100 + $buffer_percent) / 100" | bc -l 2>/dev/null || echo "$current_price")
    printf "%.0f" "$recommended"
}

TX_ARGS=()
case "$NETWORK" in
    baseSepolia)
        # Check if manual gas price is set, otherwise use current + buffer
        if [[ -n "${BASE_GAS_PRICE_GWEI:-}" ]]; then
            GAS_GWEI="$BASE_GAS_PRICE_GWEI"
        else
            current_gas=$(get_current_gas_price "$RPC_URL")
            if [[ "$current_gas" != "0" && "$current_gas" -gt 0 ]]; then
                recommended_gas=$(get_recommended_gas_price "$current_gas" 30)
                GAS_GWEI=${recommended_gas:-10}
                print_status "Current Base Sepolia gas: ${current_gas} gwei, using ${GAS_GWEI} gwei (30% buffer)"
            else
                GAS_GWEI=${GAS_GWEI:-10}
                print_status "Using default gas price: ${GAS_GWEI} gwei for Base Sepolia"
            fi
        fi
        TX_ARGS+=(--legacy --gas-price $(cast to-wei "$GAS_GWEI" gwei))
        ;;
    baseMainnet)
        # Check if manual gas price is set, otherwise use current + buffer
        if [[ -n "${BASE_GAS_PRICE_GWEI:-}" ]]; then
            GAS_GWEI="$BASE_GAS_PRICE_GWEI"
        else
            current_gas=$(get_current_gas_price "$RPC_URL")
            if [[ "$current_gas" != "0" && "$current_gas" -gt 0 ]]; then
                recommended_gas=$(get_recommended_gas_price "$current_gas" 20)
                GAS_GWEI=${recommended_gas:-3}
                print_status "Current Base mainnet gas: ${current_gas} gwei, using ${GAS_GWEI} gwei (20% buffer)"
            else
                GAS_GWEI=${GAS_GWEI:-3}
                print_status "Using default gas price: ${GAS_GWEI} gwei for Base mainnet"
            fi
        fi
        TX_ARGS+=(--legacy --gas-price $(cast to-wei "$GAS_GWEI" gwei))
        ;;
    ethMainnet)
        # Check if manual gas price is set
        if [[ -n "${ETH_GAS_PRICE_GWEI:-}" ]]; then
            GAS_GWEI="$ETH_GAS_PRICE_GWEI"
            TX_ARGS+=(--legacy --gas-price $(cast to-wei "$GAS_GWEI" gwei))
            print_status "Using manual gas price: ${GAS_GWEI} gwei for Ethereum mainnet"
        else
            # Use EIP-1559 with current gas price monitoring
            current_gas=$(get_current_gas_price "$RPC_URL")
            if [[ "$current_gas" != "0" ]]; then
                print_status "Current network gas price: ${current_gas} gwei"
                recommended_gas=$(get_recommended_gas_price "$current_gas" 25)
                print_status "Recommended gas price: ${recommended_gas} gwei (25% buffer)"
                print_warning "If transactions get stuck, set ETH_GAS_PRICE_GWEI=${recommended_gas} for faster confirmation"
            fi
            print_status "Using EIP-1559 transactions for Ethereum mainnet"
            
            # Optional: Add custom gas settings if needed
            if [[ -n "${ETH_GAS_LIMIT:-}" ]]; then
                TX_ARGS+=(--gas-limit "$ETH_GAS_LIMIT")
                print_status "Using custom gas limit: $ETH_GAS_LIMIT"
            fi
        fi
        ;;
    local)
        print_status "Using default gas settings for local network"
        ;;
esac

DEPLOYER_ADDR=$(cast wallet address --private-key "$DEPLOYER_PRIVATE_KEY")

print_header() {
  echo
  print_status "=== Arena Two - Voting Manager ==="
  print_status "Network: ${NETWORK}"
  print_status "RPC URL: ${RPC_URL}"
  print_status "Deployer: ${DEPLOYER_ADDR}"
  print_status "Contract: <resolved in script>"
  case "$NETWORK" in
    baseSepolia|baseMainnet)
      print_status "Tx Type: legacy (Base)"
      print_status "Gas (gwei): ${GAS_GWEI}"
      ;;
    ethMainnet)
      print_status "Tx Type: EIP-1559"
      if [[ -n "${ETH_GAS_LIMIT:-}" ]]; then
        print_status "Gas Limit: ${ETH_GAS_LIMIT}"
      fi
      ;;
    local)
      print_status "Tx Type: default"
      ;;
  esac
  print_status "Action: ${ACTION}"
  echo
}

confirm_or_exit() {
  if [[ "${FORCE:-}" == "1" ]]; then
    return 0
  fi
  read -p "Are you sure you want to proceed? (y/N): " -n 1 -r; echo
  [[ $REPLY =~ ^[Yy]$ ]] || { echo "Aborted"; exit 1; }
}

run_script() {
  local script_path="$1"; shift
  forge script "$script_path" \
    --rpc-url "$RPC_URL" \
    --broadcast \
    --private-key "$DEPLOYER_PRIVATE_KEY" \
    ${TX_ARGS[@]} \
    -vvv | cat
}

case "$ACTION" in
  open)
    print_header; confirm_or_exit
    run_script script/voting/OpenQuestion.s.sol
    ;;
  close)
    print_header; confirm_or_exit
    run_script script/voting/CloseQuestion.s.sol
    ;;
  set-price)
    print_header; confirm_or_exit
    run_script script/voting/SetPricePerVote.s.sol
    ;;
  set-options)
    print_header; confirm_or_exit
    run_script script/voting/SetQuestionOptions.s.sol
    ;;
  *)
    echo "Unknown action: $ACTION" >&2; exit 1 ;;
esac
