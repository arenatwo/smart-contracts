#!/usr/bin/env bash
set -euo pipefail

##
## Vesting deployment script
##
## Usage:
##   scripts/vesting/deploy_vesting.sh <network>
##
## Networks:
##   bscTestnet | bscMainnet | ethMainnet | local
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
  echo "  BSC_GAS_PRICE_GWEI    - Fixed gas price for BSC networks"
  echo "  ETH_GAS_LIMIT         - Custom gas limit for Ethereum"
  echo "  GAS_PRICE_GWEI        - Legacy gas price for BSC (fallback)"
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

if [[ -z "$NETWORK" ]]; then print_error "Network must be specified (bscTestnet|bscMainnet|ethMainnet|local)"; show_help; exit 1; fi

RPC_URL=""
RPC_FALLBACKS=()
case "$NETWORK" in
  bscTestnet) 
    RPC_URL="${BSC_TESTNET_RPC_URL:-}"
    # Fallback RPC endpoints for BSC testnet
    RPC_FALLBACKS=(
      "https://rpc.ankr.com/bsc_testnet_chapel"
      "https://data-seed-prebsc-1-s1.binance.org:8545"
      "https://data-seed-prebsc-2-s1.binance.org:8545"
    )
    ;;
  bscMainnet) 
    RPC_URL="${BSC_MAINNET_RPC_URL:-}"
    # Fallback RPC endpoints for BSC mainnet
    RPC_FALLBACKS=(
      "https://bsc-dataseed1.binance.org"
      "https://bsc-dataseed2.binance.org"
      "https://rpc.ankr.com/bsc"
    )
    ;;
  ethMainnet) RPC_URL="${ETH_MAINNET_RPC_URL:-}" ;;
  local)      RPC_URL="http://localhost:8545" ;;
  *) print_error "Unknown network: \"$NETWORK\""; exit 1 ;;
esac

# Function to test RPC connectivity with a more robust check
test_rpc() {
  local url="$1"
  if command -v timeout >/dev/null 2>&1; then
    if timeout 5 cast block-number --rpc-url "$url" >/dev/null 2>&1 && \
       timeout 5 cast chain-id --rpc-url "$url" >/dev/null 2>&1; then
      return 0
    else
      return 1
    fi
  else
    if cast block-number --rpc-url "$url" >/dev/null 2>&1 && \
       cast chain-id --rpc-url "$url" >/dev/null 2>&1; then
      return 0
    else
      return 1
    fi
  fi
}

# Try to find a working RPC endpoint
if [[ "$NETWORK" != "local" ]]; then
  if [[ -z "$RPC_URL" ]]; then
    print_warning "No RPC URL configured for network: \"$NETWORK\""
    if [[ ${#RPC_FALLBACKS[@]} -gt 0 ]]; then
      print_status "Trying fallback RPC endpoints..."
      for fallback in "${RPC_FALLBACKS[@]}"; do
        if test_rpc "$fallback"; then
          RPC_URL="$fallback"
          print_success "Using fallback RPC: $fallback"
          break
        else
          print_warning "Fallback RPC failed: $fallback"
        fi
      done
    fi
    if [[ -z "$RPC_URL" ]]; then
      print_error "RPC URL not configured and all fallbacks failed for network: \"$NETWORK\""
      exit 1
    fi
  else
    print_status "Testing RPC connectivity..."
    if ! test_rpc "$RPC_URL"; then
      print_warning "Configured RPC URL is not responding: $RPC_URL"
      if [[ ${#RPC_FALLBACKS[@]} -gt 0 ]]; then
        print_status "Trying fallback RPC endpoints..."
        for fallback in "${RPC_FALLBACKS[@]}"; do
          if test_rpc "$fallback"; then
            RPC_URL="$fallback"
            print_success "Switched to fallback RPC: $fallback"
            break
          else
            print_warning "Fallback RPC failed: $fallback"
          fi
        done
      fi
      if ! test_rpc "$RPC_URL"; then
        print_warning "RPC connectivity test failed, but proceeding with deployment..."
        print_warning "The script will automatically retry with fallbacks if deployment fails."
      fi
    else
      print_success "RPC connectivity test passed: $RPC_URL"
    fi
  fi
fi

if [[ "$DRY_RUN" = false ]]; then
  [[ -n "${DEPLOYER_PRIVATE_KEY:-}" ]] || { print_error "DEPLOYER_PRIVATE_KEY is not set"; exit 1; }
  if [[ "$NETWORK" != "local" ]]; then
    case "$NETWORK" in
      bscTestnet|bscMainnet)
        [[ -n "${BSCSCAN_API_KEY:-}" ]] || { print_error "BSCSCAN_API_KEY is not set"; exit 1; } ;;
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
    bscTestnet|bscMainnet)
      VERIFY_ARGS=(--verify --verifier etherscan --etherscan-api-key "$BSCSCAN_API_KEY") ;;
    ethMainnet)
      if [[ -n "${ETHERSCAN_API_KEY:-}" ]]; then VERIFY_ARGS=(--verify --verifier etherscan --etherscan-api-key "$ETHERSCAN_API_KEY"); fi ;;
  esac
fi

get_current_gas_price() { local gas=$(cast gas-price --rpc-url "$RPC_URL" 2>/dev/null || echo "0"); cast to-unit "$gas" gwei 2>/dev/null || echo "0"; }
get_recommended_gas_price() { local cur="$1"; local buf="${2:-20}"; local rec=$(echo "$cur * (100 + $buf) / 100" | bc -l 2>/dev/null || echo "$cur"); printf "%.0f" "$rec"; }

GAS_ARGS=()
case "$NETWORK" in
  bscTestnet)
    if [[ -n "${BSC_GAS_PRICE_GWEI:-}" ]]; then GAS_PRICE_GWEI="$BSC_GAS_PRICE_GWEI"; else cur=$(get_current_gas_price); GAS_PRICE_GWEI=$(get_recommended_gas_price "$cur" 30); fi
    GAS_WEI=$(cast to-wei $GAS_PRICE_GWEI gwei); GAS_ARGS=(--legacy --with-gas-price "$GAS_WEI");;
  bscMainnet)
    if [[ -n "${BSC_GAS_PRICE_GWEI:-}" ]]; then GAS_PRICE_GWEI="$BSC_GAS_PRICE_GWEI"; else cur=$(get_current_gas_price); GAS_PRICE_GWEI=$(get_recommended_gas_price "$cur" 20); fi
    GAS_WEI=$(cast to-wei $GAS_PRICE_GWEI gwei); GAS_ARGS=(--legacy --with-gas-price "$GAS_WEI");;
  ethMainnet)
    if [[ -n "${ETH_GAS_PRICE_GWEI:-}" ]]; then GAS_WEI=$(cast to-wei $ETH_GAS_PRICE_GWEI gwei); GAS_ARGS=(--legacy --with-gas-price "$GAS_WEI"); else if [[ -n "${ETH_GAS_LIMIT:-}" ]]; then GAS_ARGS=(--gas-limit "$ETH_GAS_LIMIT"); fi; fi ;;
  local) : ;;
esac

# Function to attempt deployment with a given RPC URL
attempt_deployment() {
  local rpc_url="$1"
  if [[ "$DRY_RUN" = true ]]; then
    print_status "DRY RUN: forge script script/vesting/DeployVesting.s.sol:DeployVesting --rpc-url \"$rpc_url\" --broadcast ${GAS_ARGS[*]} ${VERIFY_ARGS[*]} -vvv"
    return 0
  else
    if forge script script/vesting/DeployVesting.s.sol:DeployVesting \
      --rpc-url "$rpc_url" \
      --broadcast ${GAS_ARGS[@]} ${VERIFY_ARGS[@]} -vvv; then
      return 0
    else
      return 1
    fi
  fi
}

# Attempt deployment with current RPC, retry with fallbacks if it fails
DEPLOYMENT_SUCCESS=false
if attempt_deployment "$RPC_URL"; then
  DEPLOYMENT_SUCCESS=true
elif [[ ${#RPC_FALLBACKS[@]} -gt 0 && "$NETWORK" != "local" ]]; then
  print_warning "Deployment failed with primary RPC. Trying fallback endpoints..."
  for fallback in "${RPC_FALLBACKS[@]}"; do
    print_status "Attempting deployment with fallback RPC: $fallback"
    if attempt_deployment "$fallback"; then
      RPC_URL="$fallback"
      DEPLOYMENT_SUCCESS=true
      print_success "Deployment succeeded with fallback RPC: $fallback"
      break
    else
      print_warning "Deployment failed with fallback RPC: $fallback"
    fi
  done
fi

if [[ "$DEPLOYMENT_SUCCESS" = false ]]; then
  print_error "Deployment failed with all RPC endpoints."
  print_error "Please check your network connection or try again later."
  exit 1
fi

print_success "Vesting deployment finished."

if [[ "$DRY_RUN" = false ]]; then
  echo; print_status "Exporting deployment artifacts..."
  EXPORT_SCRIPT_PATH="${EXPORT_SCRIPT_PATH:-tools/export-deployments.js}"
  if [[ -f "$EXPORT_SCRIPT_PATH" ]]; then node "$EXPORT_SCRIPT_PATH" && print_success "Exported"; else print_warning "Export script not found, skipping"; fi
fi


