#!/usr/bin/env bash
set -euo pipefail

##
## Staking management wrapper
##
## Usage:
##   scripts/staking/manage_staking.sh <network> <action>
##
## Actions:
##   set-window
##   set-membership
##
## Notes:
## - Testnet uses legacy txs with fixed gas price (GAS_GWEI env, default 10)
## - Private key: DEPLOYER_PRIVATE_KEY
## - RPC URLs: BSC_TESTNET_RPC_URL / BSC_MAINNET_RPC_URL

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

# -------- Constants (edit per environment) --------
STAKING_ADDR_TESTNET=${STAKING_ADDR_TESTNET:-0x46caf401f69249F81f50fe3121Ce3b9dc4213ebE}
STAKING_ADDR_MAINNET=${STAKING_ADDR_MAINNET:-0x0000000000000000000000000000000000000000}
# -----------------------------------------------

NETWORK=${1:-}
ACTION=${2:-}

if [[ -z "$NETWORK" || -z "$ACTION" ]]; then
  echo "Usage: $0 <network> <action>" >&2
  exit 1
fi

case "$NETWORK" in
  testnet) RPC_URL="${BSC_TESTNET_RPC_URL:-}" ; STAKING_ADDR="$STAKING_ADDR_TESTNET" ;;
  mainnet) RPC_URL="${BSC_MAINNET_RPC_URL:-}" ; STAKING_ADDR="$STAKING_ADDR_MAINNET" ;;
  *) echo "Unknown network: $NETWORK" >&2; exit 1 ;;
esac

[[ -n "$RPC_URL" ]] || { echo "Missing RPC URL for $NETWORK" >&2; exit 1; }
[[ -n "${DEPLOYER_PRIVATE_KEY:-}" ]] || { echo "DEPLOYER_PRIVATE_KEY not set" >&2; exit 1; }

if [[ "$STAKING_ADDR" == 0x0000000000000000000000000000000000000000 ]]; then
  echo "STAKING_ADDR for $NETWORK is zero. Please set STAKING_ADDR_${NETWORK^^} or edit constants." >&2
  exit 1
fi

TX_ARGS=()
if [[ "$NETWORK" == "testnet" ]]; then
  GAS_GWEI=${GAS_GWEI:-10}
  TX_ARGS+=(--legacy --gas-price $(cast to-wei "$GAS_GWEI" gwei))
fi

DEPLOYER_ADDR=$(cast wallet address --private-key "$DEPLOYER_PRIVATE_KEY")

print_header() {
  echo
  print_status "=== Arena Two - Staking Manager ==="
  print_status "Network: ${NETWORK}"
  print_status "RPC URL: ${RPC_URL}"
  print_status "Deployer: ${DEPLOYER_ADDR}"
  print_status "Contract: ${STAKING_ADDR}"
  if [[ "${NETWORK}" == "testnet" ]]; then
    print_status "Tx Type: legacy"
    print_status "Gas (gwei): ${GAS_GWEI}"
  else
    print_status "Tx Type: EIP-1559 (default)"
  fi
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
  local sig="$1"; shift
  forge script "$script_path" \
    --sig "$sig" "$@" \
    --rpc-url "$RPC_URL" \
    --broadcast \
    --private-key "$DEPLOYER_PRIVATE_KEY" \
    ${TX_ARGS[@]} \
    -vvv | cat
}

case "$ACTION" in
  set-window)
    print_header; confirm_or_exit
    run_script script/staking/SetTournamentWindow.s.sol "run(address)" "$STAKING_ADDR"
    ;;
  set-membership)
    print_header; confirm_or_exit
    run_script script/staking/SetMembershipNft.s.sol "run(address)" "$STAKING_ADDR"
    ;;
  *)
    echo "Unknown action: $ACTION" >&2; exit 1 ;;
esac
