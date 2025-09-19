#!/usr/bin/env bash
set -euo pipefail

##
## Voting management wrapper
##
## Usage:
##   scripts/voting/manage_voting.sh <network> <action>
##
## Actions:
##   open
##   close
##   set-price
##   set-options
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
VOTING_ADDR_TESTNET=${VOTING_ADDR_TESTNET:-0x3BA4ad201DB2a3bE6B0F0a0F05ae1608E7B6D733}
VOTING_ADDR_MAINNET=${VOTING_ADDR_MAINNET:-0x0000000000000000000000000000000000000000}
# -------------------------------------------------

NETWORK=${1:-}
ACTION=${2:-}

if [[ -z "$NETWORK" || -z "$ACTION" ]]; then
  echo "Usage: $0 <network> <action>" >&2
  exit 1
fi

# Resolve RPC and tx type
case "$NETWORK" in
  testnet)
    RPC_URL="${BSC_TESTNET_RPC_URL:-}" ; VOTING_ADDR="$VOTING_ADDR_TESTNET" ;;
  mainnet)
    RPC_URL="${BSC_MAINNET_RPC_URL:-}" ; VOTING_ADDR="$VOTING_ADDR_MAINNET" ;;
  *)
    echo "Unknown network: $NETWORK" >&2; exit 1 ;;
esac

if [[ -z "$RPC_URL" ]]; then
  echo "Missing RPC URL for $NETWORK" >&2; exit 1
fi

if [[ -z "${DEPLOYER_PRIVATE_KEY:-}" ]]; then
  echo "DEPLOYER_PRIVATE_KEY not set" >&2; exit 1
fi

if [[ "$VOTING_ADDR" == 0x0000000000000000000000000000000000000000 ]]; then
  echo "VOTING_ADDR for $NETWORK is zero. Please set VOTING_ADDR_${NETWORK^^} in env or edit constants." >&2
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
  print_status "=== Arena Two - Voting Manager ==="
  print_status "Network: ${NETWORK}"
  print_status "RPC URL: ${RPC_URL}"
  print_status "Deployer: ${DEPLOYER_ADDR}"
  print_status "Contract: ${VOTING_ADDR}"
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
  open)
    print_header; confirm_or_exit
    run_script script/voting/OpenPoll.s.sol "run(address)" "$VOTING_ADDR"
    ;;
  close)
    print_header; confirm_or_exit
    run_script script/voting/ClosePoll.s.sol "run(address)" "$VOTING_ADDR"
    ;;
  set-price)
    print_header; confirm_or_exit
    run_script script/voting/SetPricePerVote.s.sol "run(address)" "$VOTING_ADDR"
    ;;
  set-options)
    print_header; confirm_or_exit
    run_script script/voting/SetPollOptions.s.sol "run(address)" "$VOTING_ADDR"
    ;;
  *)
    echo "Unknown action: $ACTION" >&2; exit 1 ;;
esac
