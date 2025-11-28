#!/usr/bin/env bash
set -euo pipefail

##
## Membership upgrade script
##
## Usage:

## Networks:
##   ethMainnet - Ethereum Mainnet
##   bscTestnet - BSC Testnet
##   bscMainnet - BSC Mainnet
##
##   scripts/membership/upgrade_membership.sh <network> <membership_proxy_address>
##
## Notes:
## - Private key: DEPLOYER_PRIVATE_KEY
## - RPC URLs: ETH_MAINNET_RPC_URL / BSC_TESTNET_RPC_URL / BSC_MAINNET_RPC_URL
## - Gas settings: EIP-1559 for Ethereum, legacy for BSC (required)
## - BSC gas price: 3 gwei (mainnet), 10 gwei (testnet) - override with GAS_PRICE_GWEI
## - Ethereum gas: Auto EIP-1559 or manual with ETH_GAS_PRICE_GWEI
## - Optional: Set ETH_GAS_LIMIT for custom gas limit on Ethereum
## - Optional: Set ETH_GAS_PRICE_GWEI for fixed gas price on Ethereum (overrides EIP-1559)

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m'

print_status() { echo -e "${BLUE}[INFO]${NC} $1"; }
print_success() { echo -e "${GREEN}[SUCCESS]${NC} $1"; }
print_warning() { echo -e "${YELLOW}[WARNING]${NC} $1"; }
print_error() { echo -e "${RED}[ERROR]${NC} $1"; }

if [[ $# -lt 2 ]]; then
  echo "Usage: $0 <network_alias> <membership_proxy_address> [--dry-run] [--force]"
  exit 1
fi

NETWORK="$1"; shift
PROXY_ADDR="$1"; shift
DRY_RUN=false
FORCE=false

while [[ $# -gt 0 ]]; do
  case "$1" in
    --dry-run) DRY_RUN=true; shift ;;
    --force) FORCE=true; shift ;;
    *) print_error "Unknown arg: $1"; exit 1 ;;
  esac
done

if [[ -f .env ]]; then set -a; source .env; set +a; fi

RPC_URL=""
VERIFIER=""
API_KEY_VAR=""
case "$NETWORK" in
    ethMainnet) 
        RPC_URL="${ETH_MAINNET_RPC_URL:-}"
        VERIFIER="etherscan"
        API_KEY_VAR="ETHERSCAN_API_KEY"
        ;;
    bscTestnet) 
        RPC_URL="${BSC_TESTNET_RPC_URL:-}"
        # Fallback RPC endpoints for BSC testnet
        RPC_FALLBACKS=(
            "https://rpc.ankr.com/bsc_testnet_chapel"
            "https://data-seed-prebsc-1-s1.binance.org:8545"
            "https://data-seed-prebsc-2-s1.binance.org:8545"
        )
        VERIFIER="etherscan"
        API_KEY_VAR="BSCSCAN_API_KEY"
        ;;
    bscMainnet) 
        RPC_URL="${BSC_MAINNET_RPC_URL:-}"
        # Fallback RPC endpoints for BSC mainnet
        RPC_FALLBACKS=(
            "https://bsc-dataseed1.binance.org"
            "https://bsc-dataseed2.binance.org"
            "https://rpc.ankr.com/bsc"
        )
        VERIFIER="etherscan"
        API_KEY_VAR="BSCSCAN_API_KEY"
        ;;
    local)   
        RPC_URL="http://localhost:8545"
        VERIFIER=""
        API_KEY_VAR=""
        ;;
    *)       
        print_error "Unknown network: \"$NETWORK\""
        print_error "Supported networks: ethMainnet, bscTestnet, bscMainnet, local"
        exit 1 
        ;;
esac

# Function to test RPC connectivity with a more robust check
test_rpc() {
    local url="$1"
    # Test with timeout if available, otherwise just test
    if command -v timeout >/dev/null 2>&1; then
        if timeout 5 cast block-number --rpc-url "$url" >/dev/null 2>&1 && \
           timeout 5 cast chain-id --rpc-url "$url" >/dev/null 2>&1; then
            return 0
        else
            return 1
        fi
    else
        # Fallback without timeout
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
            case "$NETWORK" in
                ethMainnet) print_error "Set ETH_MAINNET_RPC_URL in your .env" ;;
                bscTestnet) print_error "Set BSC_TESTNET_RPC_URL in your .env" ;;
                bscMainnet) print_error "Set BSC_MAINNET_RPC_URL in your .env" ;;
            esac
            exit 1
        fi
    else
        # Always test the configured RPC URL before upgrade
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

if [[ -z "${DEPLOYER_PRIVATE_KEY:-}" ]]; then
    print_error "DEPLOYER_PRIVATE_KEY is not set. Add it to your .env."
    exit 1
fi
if [[ "$NETWORK" != "local" && -n "$API_KEY_VAR" ]]; then
    if [[ -z "${!API_KEY_VAR:-}" ]]; then
        print_error "$API_KEY_VAR is not set. Add it to your .env."
        exit 1
    fi
fi

print_status "Upgrading ATWOMemberNFT at $PROXY_ADDR on $NETWORK"

confirm() {
  print_warning "This will upgrade the ATWOMemberNFT proxy implementation."
  read -p "Proceed? (y/N): " -n 1 -r; echo
  [[ $REPLY =~ ^[Yy]$ ]] || { print_status "Aborted"; exit 0; }
}

if [[ "$FORCE" = false ]]; then confirm; fi

VERIFY_ARGS=()
if [[ "$NETWORK" != "local" && -n "$VERIFIER" && -n "$API_KEY_VAR" ]]; then
    if [[ -n "${!API_KEY_VAR:-}" ]]; then
        API_KEY="${!API_KEY_VAR}"
        VERIFY_ARGS=(--verify --verifier "$VERIFIER" --etherscan-api-key "$API_KEY")
    else
        print_warning "API key not found for $API_KEY_VAR, verification disabled."
    fi
else
    print_warning "Local network detected: verification disabled."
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

GAS_ARGS=()
case "$NETWORK" in
    bscTestnet)
        # Check if manual gas price is set, otherwise use current + buffer
        if [[ -n "${BSC_GAS_PRICE_GWEI:-}" ]]; then
            GAS_PRICE_GWEI="$BSC_GAS_PRICE_GWEI"
        else
            current_gas=$(get_current_gas_price "$RPC_URL")
            if [[ "$current_gas" != "0" && "$current_gas" -gt 0 ]]; then
                recommended_gas=$(get_recommended_gas_price "$current_gas" 30)
                GAS_PRICE_GWEI=${recommended_gas:-10}
                print_status "Current BSC testnet gas: ${current_gas} gwei, using ${GAS_PRICE_GWEI} gwei (30% buffer)"
            else
                GAS_PRICE_GWEI=${GAS_PRICE_GWEI:-10}
                print_status "Using default gas price: ${GAS_PRICE_GWEI} gwei for BSC testnet"
            fi
        fi
        GAS_WEI=$(cast to-wei $GAS_PRICE_GWEI gwei)
        print_status "Using legacy tx with gasPrice ${GAS_PRICE_GWEI} gwei for BSC testnet"
        GAS_ARGS=(--legacy --with-gas-price "$GAS_WEI")
        ;;
    bscMainnet)
        # Check if manual gas price is set, otherwise use current + buffer
        if [[ -n "${BSC_GAS_PRICE_GWEI:-}" ]]; then
            GAS_PRICE_GWEI="$BSC_GAS_PRICE_GWEI"
        else
            current_gas=$(get_current_gas_price "$RPC_URL")
            if [[ "$current_gas" != "0" && "$current_gas" -gt 0 ]]; then
                recommended_gas=$(get_recommended_gas_price "$current_gas" 20)
                GAS_PRICE_GWEI=${recommended_gas:-3}
                print_status "Current BSC mainnet gas: ${current_gas} gwei, using ${GAS_PRICE_GWEI} gwei (20% buffer)"
            else
                GAS_PRICE_GWEI=${GAS_PRICE_GWEI:-3}
                print_status "Using default gas price: ${GAS_PRICE_GWEI} gwei for BSC mainnet"
            fi
        fi
        GAS_WEI=$(cast to-wei $GAS_PRICE_GWEI gwei)
        print_status "Using legacy tx with gasPrice ${GAS_PRICE_GWEI} gwei for BSC mainnet"
        print_status "Note: BSC uses legacy transactions (no EIP-1559 support)"
        GAS_ARGS=(--legacy --with-gas-price "$GAS_WEI")
        ;;
    ethMainnet)
        # Check if manual gas price is set
        if [[ -n "${ETH_GAS_PRICE_GWEI:-}" ]]; then
            GAS_PRICE_GWEI="$ETH_GAS_PRICE_GWEI"
            GAS_WEI=$(cast to-wei $GAS_PRICE_GWEI gwei)
            print_status "Using manual gas price: ${GAS_PRICE_GWEI} gwei for Ethereum mainnet"
            GAS_ARGS=(--legacy --with-gas-price "$GAS_WEI")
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
                GAS_ARGS=(--gas-limit "$ETH_GAS_LIMIT")
                print_status "Using custom gas limit: $ETH_GAS_LIMIT"
            fi
        fi
        ;;
    local)
        print_status "Using default gas settings for local network"
        ;;
esac

# Function to attempt upgrade with a given RPC URL
attempt_upgrade() {
  local rpc_url="$1"
  if [[ "$DRY_RUN" = true ]]; then
    print_status "DRY RUN: forge script script/membership/UpgradeMembership.s.sol:UpgradeMembership --rpc-url $rpc_url --broadcast ${GAS_ARGS[*]} ${VERIFY_ARGS[*]} --sig 'run(address)' $PROXY_ADDR -vvv"
    return 0
  else
    if forge script script/membership/UpgradeMembership.s.sol:UpgradeMembership \
      --rpc-url "$rpc_url" \
      --broadcast ${GAS_ARGS[@]} ${VERIFY_ARGS[@]} \
      --sig "run(address)" "$PROXY_ADDR" -vvv; then
      return 0
    else
      return 1
    fi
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

print_success "Upgrade finished."

# Export deployment artifacts if operation was successful
if [[ "$DRY_RUN" = false ]]; then
  echo
  print_status "Exporting deployment artifacts..."
  EXPORT_SCRIPT_PATH="${EXPORT_SCRIPT_PATH:-tools/export-deployments.js}"
  if [[ -f "$EXPORT_SCRIPT_PATH" ]]; then
    node "$EXPORT_SCRIPT_PATH"
    print_success "Deployment artifacts exported successfully!"
  else
    print_warning "Export script not found at $EXPORT_SCRIPT_PATH, skipping artifact export"
  fi
fi


