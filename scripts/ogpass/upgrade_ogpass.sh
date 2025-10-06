#!/usr/bin/env bash
set -euo pipefail

##
## OG Pass upgrade script
##
## Usage:
##   scripts/ogpass/upgrade_ogpass.sh <network> <action> <new_implementation_address>
##
## Actions:
##   rarity     - Upgrade OG Pass Rarity contracts (Rookie & Pro)
##   simple     - Upgrade OG Pass Simple contract (Champion)
##   sale       - Upgrade OG Pass Sale contract
##
## Notes:
## - Private key: DEPLOYER_PRIVATE_KEY
## - RPC URLs: BSC_TESTNET_RPC_URL / BSC_MAINNET_RPC_URL
## - Requires new implementation address as third parameter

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
NEW_IMPL=${3:-}
[[ -n "$NETWORK" && -n "$ACTION" && -n "$NEW_IMPL" ]] || { 
  echo "Usage: $0 <network> <action> <new_implementation_address>" >&2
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

# Validate address format
if [[ ! "$NEW_IMPL" =~ ^0x[a-fA-F0-9]{40}$ ]]; then
  print_error "Invalid address format: $NEW_IMPL"
  exit 1
fi

upgrade_contract() {
  local contract_name="$1"
  local contract_address="$2"
  print_status "Upgrading $contract_name to $NEW_IMPL"
  
  # Call upgradeToAndCall with empty data
  cast send "$contract_address" "upgradeToAndCall(address,bytes)" "$NEW_IMPL" "0x" \
    --rpc-url "$RPC_URL" --private-key "$DEPLOYER_PRIVATE_KEY"
  
  print_success "$contract_name upgraded successfully"
}

case "$ACTION" in
  rarity)
    # Get addresses from NetworkAddresses (you'll need to update these after deployment)
    ROOKIE_ADDR=$(cast call --rpc-url "$RPC_URL" "0x0000000000000000000000000000000000000000" "rookiePass()" | sed 's/0x0000000000000000000000000000000000000000/0x0000000000000000000000000000000000000000/')
    PRO_ADDR=$(cast call --rpc-url "$RPC_URL" "0x0000000000000000000000000000000000000000" "proPass()" | sed 's/0x0000000000000000000000000000000000000000/0x0000000000000000000000000000000000000000/')
    
    print_warning "Please update NetworkAddresses.sol with actual addresses before running upgrades"
    print_status "Upgrading Rookie Pass: $ROOKIE_ADDR"
    print_status "Upgrading Pro Pass: $PRO_ADDR"
    print_warning "Manual upgrade required - use cast send commands with actual addresses"
    ;;
  simple)
    CHAMPION_ADDR=$(cast call --rpc-url "$RPC_URL" "0x0000000000000000000000000000000000000000" "championPass()" | sed 's/0x0000000000000000000000000000000000000000/0x0000000000000000000000000000000000000000/')
    print_warning "Please update NetworkAddresses.sol with actual addresses before running upgrades"
    print_status "Upgrading Champion Pass: $CHAMPION_ADDR"
    print_warning "Manual upgrade required - use cast send commands with actual addresses"
    ;;
  sale)
    SALE_ADDR=$(cast call --rpc-url "$RPC_URL" "0x0000000000000000000000000000000000000000" "ogPassSale()" | sed 's/0x0000000000000000000000000000000000000000/0x0000000000000000000000000000000000000000/')
    print_warning "Please update NetworkAddresses.sol with actual addresses before running upgrades"
    print_status "Upgrading OG Pass Sale: $SALE_ADDR"
    print_warning "Manual upgrade required - use cast send commands with actual addresses"
    ;;
  *)
    print_error "Unknown action: $ACTION"
    echo "Actions: rarity, simple, sale" >&2
    exit 1
    ;;
esac

print_warning "This script requires manual address updates in NetworkAddresses.sol"
print_status "After updating addresses, use: cast send <contract> 'upgradeToAndCall(address,bytes)' <new_impl> '0x'"
