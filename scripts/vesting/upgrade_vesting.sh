#!/usr/bin/env bash
set -euo pipefail

##
## Vesting upgrade script
##
## Usage:
##   scripts/vesting/upgrade_vesting.sh <network>
##
## Networks:
##   bsc_testnet  - BSC Testnet
##   bsc          - BSC Mainnet
##   base_testnet - Base Sepolia Testnet
##   base         - Base Mainnet
##   local
##

RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; BLUE='\033[0;34m'; NC='\033[0m'
print_status() { echo -e "${BLUE}[INFO]${NC} $1"; }
print_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }

command -v forge >/dev/null 2>&1 || { print_error "forge not found. Install Foundry (foundryup)."; exit 1; }

if [[ -f .env ]]; then set -a; source .env; set +a; else print_warning ".env not found. Proceeding"; fi

NETWORK=${1:-}

RPC_FALLBACKS=()
case "$NETWORK" in
  bsc_testnet) 
    RPC_URL="${BSC_TESTNET_RPC_URL:-}"
    # Fallback RPC endpoints for BSC testnet
    RPC_FALLBACKS=(
      "https://rpc.ankr.com/bsc_testnet_chapel"
      "https://data-seed-prebsc-1-s1.binance.org:8545"
      "https://data-seed-prebsc-2-s1.binance.org:8545"
    )
    ;;
  bsc) 
    RPC_URL="${BSC_MAINNET_RPC_URL:-}"
    # Fallback RPC endpoints for BSC mainnet
    RPC_FALLBACKS=(
      "https://bsc-dataseed1.binance.org"
      "https://bsc-dataseed2.binance.org"
      "https://rpc.ankr.com/bsc"
    )
    ;;
  base_testnet)
    RPC_URL="${BASE_TESTNET_RPC_URL:-}"
    # Fallback RPC endpoints for Base Sepolia testnet
    RPC_FALLBACKS=(
      "https://sepolia.base.org"
      "https://base-sepolia.blockpi.network/v1/rpc/public"
      "https://rpc.ankr.com/base_sepolia"
    )
    ;;
  base)
    RPC_URL="${BASE_MAINNET_RPC_URL:-}"
    # Fallback RPC endpoints for Base mainnet
    RPC_FALLBACKS=(
      "https://mainnet.base.org"
      "https://base.llamarpc.com"
      "https://rpc.ankr.com/base"
    )
    ;;
  local)      RPC_URL="http://localhost:8545" ;;
  *) print_error "Unknown network: $NETWORK"; exit 1 ;;
esac

# Function to test RPC connectivity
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
  if [[ -z "${RPC_URL:-}" ]]; then
    print_warning "No RPC URL configured for network: $NETWORK"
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
    if [[ -z "${RPC_URL:-}" ]]; then
      print_error "RPC URL not configured and all fallbacks failed"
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
        print_warning "RPC connectivity test failed, but proceeding with upgrade..."
        print_warning "The script will automatically retry with fallbacks if upgrade fails."
      fi
    else
      print_success "RPC connectivity test passed: $RPC_URL"
    fi
  fi
fi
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
  bsc_testnet)
    cur=$(get_current_gas_price); GAS_PRICE_GWEI=$(get_recommended_gas_price "$cur" 30); GAS_WEI=$(cast to-wei $GAS_PRICE_GWEI gwei); GAS_ARGS=(--legacy --with-gas-price "$GAS_WEI");;
  bsc)
    cur=$(get_current_gas_price); GAS_PRICE_GWEI=$(get_recommended_gas_price "$cur" 20); GAS_WEI=$(cast to-wei $GAS_PRICE_GWEI gwei); GAS_ARGS=(--legacy --with-gas-price "$GAS_WEI");;
  base_testnet)
    print_status "Using EIP-1559 transactions for Base Sepolia testnet";;
  base)
    print_status "Using EIP-1559 transactions for Base mainnet";;
  local) : ;;
esac

# Verification args
VERIFY_ARGS=()
if [[ "$NETWORK" != "local" ]]; then
  # Etherscan V2 API - use --chain with numeric chainid for automatic detection
  case "$NETWORK" in
    bsc_testnet)
      VERIFY_ARGS=(--verify --verifier etherscan --verifier-url "https://api.etherscan.io/v2/api?chainid=97" --etherscan-api-key "${ETHERSCAN_API_KEY:-}") ;;
    bsc)
      VERIFY_ARGS=(--verify --verifier etherscan --verifier-url "https://api.etherscan.io/v2/api?chainid=56" --etherscan-api-key "${ETHERSCAN_API_KEY:-}") ;;
    base_testnet)
      VERIFY_ARGS=(--verify --verifier etherscan --verifier-url "https://api.etherscan.io/v2/api?chainid=84532" --etherscan-api-key "${ETHERSCAN_API_KEY:-}") ;;
    base)
      VERIFY_ARGS=(--verify --verifier etherscan --verifier-url "https://api.etherscan.io/v2/api?chainid=8453" --etherscan-api-key "${ETHERSCAN_API_KEY:-}") ;;
  esac
else
  print_warning "Local network detected: verification disabled."
fi

# Function to attempt upgrade with a given RPC URL
attempt_upgrade() {
  local rpc_url="$1"
  if forge script script/vesting/UpgradeVesting.s.sol:UpgradeVesting \
    --rpc-url "$rpc_url" \
    --broadcast ${GAS_ARGS[@]} ${VERIFY_ARGS[@]} -vvv; then
    return 0
  else
    return 1
  fi
}

# Attempt upgrade with current RPC, retry with fallbacks if it fails
UPGRADE_SUCCESS=false
if attempt_upgrade "$RPC_URL"; then
  UPGRADE_SUCCESS=true
elif [[ ${#RPC_FALLBACKS[@]} -gt 0 && "$NETWORK" != "local" ]]; then
  print_warning "Upgrade failed with primary RPC. Trying fallback endpoints..."
  for fallback in "${RPC_FALLBACKS[@]}"; do
    print_status "Attempting upgrade with fallback RPC: $fallback"
    if attempt_upgrade "$fallback"; then
      RPC_URL="$fallback"
      UPGRADE_SUCCESS=true
      print_success "Upgrade succeeded with fallback RPC: $fallback"
      break
    else
      print_warning "Upgrade failed with fallback RPC: $fallback"
    fi
  done
fi

if [[ "$UPGRADE_SUCCESS" = false ]]; then
  print_error "Upgrade failed with all RPC endpoints."
  print_error "Please check your network connection or try again later."
  exit 1
fi

print_success "Vesting upgrade finished."


