#!/usr/bin/env bash
set -euo pipefail

##
## Membership upgrade script
##
## Usage:

## Networks:
##   bsc_testnet  - BSC Testnet
##   bsc          - BSC Mainnet
##   base_testnet - Base Sepolia Testnet
##   base         - Base Mainnet
##
##   scripts/membership/upgrade_membership.sh <network> <membership_proxy_address>
##
## Notes:
## - Private key: DEPLOYER_PRIVATE_KEY
## - BSC gas price: 3 gwei (bsc), 10 gwei (bsc_testnet) - override with GAS_PRICE_GWEI
## - Base uses EIP-1559 (no legacy transactions needed)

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
    bsc_testnet) 
        RPC_URL="${BSC_TESTNET_RPC_URL:-}"
        # Fallback RPC endpoints for BSC testnet
        RPC_FALLBACKS=(
            "https://rpc.ankr.com/bsc_testnet_chapel"
            "https://data-seed-prebsc-1-s1.binance.org:8545"
            "https://data-seed-prebsc-2-s1.binance.org:8545"
        )
        VERIFIER="etherscan"
        API_KEY_VAR="ETHERSCAN_API_KEY"
        ;;
    bsc) 
        RPC_URL="${BSC_MAINNET_RPC_URL:-}"
        # Fallback RPC endpoints for BSC mainnet
        RPC_FALLBACKS=(
            "https://bsc-dataseed1.binance.org"
            "https://bsc-dataseed2.binance.org"
            "https://rpc.ankr.com/bsc"
        )
        VERIFIER="etherscan"
        API_KEY_VAR="ETHERSCAN_API_KEY"
        ;;
    base_testnet)
        RPC_URL="${BASE_TESTNET_RPC_URL:-}"
        # Fallback RPC endpoints for Base Sepolia testnet
        RPC_FALLBACKS=(
            "https://sepolia.base.org"
            "https://base-sepolia.blockpi.network/v1/rpc/public"
            "https://rpc.ankr.com/base_sepolia"
        )
        VERIFIER="etherscan"
        API_KEY_VAR="ETHERSCAN_API_KEY"
        ;;
    base)
        RPC_URL="${BASE_MAINNET_RPC_URL:-}"
        # Fallback RPC endpoints for Base mainnet
        RPC_FALLBACKS=(
            "https://mainnet.base.org"
            "https://base.llamarpc.com"
            "https://rpc.ankr.com/base"
        )
        VERIFIER="etherscan"
        API_KEY_VAR="ETHERSCAN_API_KEY"
        ;;
    local)   
        RPC_URL="http://localhost:8545"
        VERIFIER=""
        API_KEY_VAR=""
        ;;
    *)       
        print_error "Unknown network: \"$NETWORK\""
        print_error "Supported networks: bsc_testnet, bsc, base_testnet, base, local"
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
                bsc_testnet) print_error "Set BSC_TESTNET_RPC_URL in your .env" ;;
                bsc) print_error "Set BSC_MAINNET_RPC_URL in your .env" ;;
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
if [[ "$NETWORK" != "local" ]]; then
    # Etherscan V2 API - unified API with chainid parameter
    case "$NETWORK" in
        bsc_testnet)
            VERIFY_ARGS=(--verify --verifier etherscan --verifier-url "https://api.etherscan.io/v2/api?chainid=97" --etherscan-api-key "${ETHERSCAN_API_KEY:-}")
            ;;
        bsc)
            VERIFY_ARGS=(--verify --verifier etherscan --verifier-url "https://api.etherscan.io/v2/api?chainid=56" --etherscan-api-key "${ETHERSCAN_API_KEY:-}")
            ;;
        base_testnet)
            VERIFY_ARGS=(--verify --verifier etherscan --verifier-url "https://api.etherscan.io/v2/api?chainid=84532" --etherscan-api-key "${ETHERSCAN_API_KEY:-}")
            ;;
        base)
            VERIFY_ARGS=(--verify --verifier etherscan --verifier-url "https://api.etherscan.io/v2/api?chainid=8453" --etherscan-api-key "${ETHERSCAN_API_KEY:-}")
            ;;
    esac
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
    bsc_testnet)
        # Check if manual gas price is set, otherwise use current + buffer
        if [[ -n "${GAS_PRICE_GWEI:-}" ]]; then
            GAS_PRICE_GWEI="$GAS_PRICE_GWEI"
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
    bsc)
        # Check if manual gas price is set, otherwise use current + buffer
        if [[ -n "${GAS_PRICE_GWEI:-}" ]]; then
            GAS_PRICE_GWEI="$GAS_PRICE_GWEI"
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
    base_testnet)
        # Base supports EIP-1559, no legacy transactions needed
        print_status "Using EIP-1559 transactions for Base Sepolia testnet"
        ;;
    base)
        # Base supports EIP-1559, no legacy transactions needed
        print_status "Using EIP-1559 transactions for Base mainnet"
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


