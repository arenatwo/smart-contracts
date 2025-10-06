#!/usr/bin/env bash
set -euo pipefail

##
## OG Pass management script
##
## Usage:
##   scripts/ogpass/manage_ogpass.sh <network> <action>
##
## Actions:
##   config-sale    - Configure OG Pass Sale (prices, supplies, start times)
##   set-uris       - Set URIs for all passes
##   set-rookie     - Set URIs for Rookie Pass only
##   set-pro        - Set URIs for Pro Pass only
##   set-champion   - Set URIs for Champion Pass only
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
  echo "Actions: config-sale, set-uris, set-rookie, set-pro, set-champion" >&2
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

run_uri_script() {
  local script_name="$1"
  local description="$2"
  print_status "$description"
  forge script "$script_name" --rpc-url "$RPC_URL" --broadcast --private-key "$DEPLOYER_PRIVATE_KEY" -vvv || print_warning "$description failed"
}

case "$ACTION" in
  config-sale)
    run_script "script/ogpass/ConfigureOGPassSale.s.sol:ConfigureOGPassSale" "Configuring OG Pass Sale"
    ;;
  set-uris)
    print_status "Setting URIs for all passes"
    run_uri_script "script/ogpass/SetRookiePassURIs.s.sol:SetRookiePassURIs" "Setting Rookie Pass URIs"
    run_uri_script "script/ogpass/SetProPassURIs.s.sol:SetProPassURIs" "Setting Pro Pass URIs"
    run_uri_script "script/ogpass/SetChampionPassURI.s.sol:SetChampionPassURI" "Setting Champion Pass URI"
    print_success "URI configuration completed"
    ;;
  set-rookie)
    run_uri_script "script/ogpass/SetRookiePassURIs.s.sol:SetRookiePassURIs" "Setting Rookie Pass URIs"
    ;;
  set-pro)
    run_uri_script "script/ogpass/SetProPassURIs.s.sol:SetProPassURIs" "Setting Pro Pass URIs"
    ;;
  set-champion)
    run_uri_script "script/ogpass/SetChampionPassURI.s.sol:SetChampionPassURI" "Setting Champion Pass URI"
    ;;
  *)
    print_error "Unknown action: $ACTION"
    echo "Actions: config-sale, set-uris, set-rookie, set-pro, set-champion" >&2
    exit 1
    ;;
esac
