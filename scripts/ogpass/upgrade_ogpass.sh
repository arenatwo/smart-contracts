#!/usr/bin/env bash
set -euo pipefail

##
## OG Pass upgrade script
##
## Usage:
##   scripts/ogpass/upgrade_ogpass.sh <network> <action>
##
## Networks:
##   ethMainnet - Ethereum Mainnet
##   bscTestnet - BSC Testnet
##   bscMainnet - BSC Mainnet
##
## Actions:
##   rarity     - Upgrade OG Pass Rarity contracts (Rookie & Pro)
##   simple     - Upgrade OG Pass Simple contract (Champion)
##   sale       - Upgrade OG Pass Sale contract
##
## Notes:
## - Private key: DEPLOYER_PRIVATE_KEY
## - RPC URLs: ETH_MAINNET_RPC_URL / BSC_TESTNET_RPC_URL / BSC_MAINNET_RPC_URL
## - Gas settings: EIP-1559 for Ethereum, legacy for BSC (required)
## - BSC gas price: 3 gwei (mainnet), 10 gwei (testnet) - override with GAS_PRICE_GWEI
## - Optional: Set ETH_GAS_LIMIT for custom gas limit on Ethereum
## - This script automatically deploys new implementations and upgrades proxies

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
    echo "Usage: $0 [OPTIONS] [NETWORK_ALIAS] [ACTION]"
    echo
    echo "Options:"
    echo "  -h, --help      Show this help"
    echo "  -d, --dry-run   Print commands without executing"
    echo "  -f, --force     Skip confirmation"
    echo
    echo "Actions:"
    echo "  rarity     - Upgrade OG Pass Rarity contracts (Rookie & Pro)"
    echo "  simple     - Upgrade OG Pass Simple contract (Champion)"
    echo "  sale       - Upgrade OG Pass Sale contract"
    echo
    echo "Examples:"
    echo "  $0 bscTestnet rarity"
    echo "  $0 --dry-run ethMainnet sale"
    echo "  $0 bscMainnet simple"
}

# Dependencies
command -v forge >/dev/null 2>&1 || { print_error "forge not found. Install Foundry (foundryup)."; exit 1; }
command -v cast >/dev/null 2>&1 || { print_error "cast not found. Install Foundry (foundryup)."; exit 1; }

# Load .env for validation if present (Foundry loads it automatically at runtime)
if [[ -f .env ]]; then
    set -a; source .env; set +a
else
    print_warning ".env not found. Proceeding if foundry.toml endpoints and DEPLOYER_PRIVATE_KEY are configured."
fi

DRY_RUN=false
FORCE=false
NETWORK=""
ACTION=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        -h|--help) show_help; exit 0 ;;
        -d|--dry-run) DRY_RUN=true; shift ;;
        -f|--force) FORCE=true; shift ;;
        *) 
            if [[ -z "$NETWORK" ]]; then 
                NETWORK="$1"; shift
            elif [[ -z "$ACTION" ]]; then
                ACTION="$1"; shift
            else 
                print_error "Unknown arg: $1"; show_help; exit 1
            fi
            ;;
    esac
done

if [[ -z "$NETWORK" || -z "$ACTION" ]]; then
    print_error "Network and action must be specified"
    show_help; exit 1
fi

RPC_URL=""
RPC_FALLBACKS=()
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

if [[ "$DRY_RUN" = false ]]; then
    if [[ -z "${DEPLOYER_PRIVATE_KEY:-}" ]]; then
        print_error "DEPLOYER_PRIVATE_KEY is not set. Add it to your .env."
        exit 1
    fi
fi

# Validate action
case "$ACTION" in
    rarity|simple|sale) ;;
    *) print_error "Invalid action: $ACTION. Must be one of: rarity, simple, sale"; exit 1 ;;
esac

# Display upgrade information
RPC_URL_DISPLAY="$RPC_URL"
if [[ -z "$RPC_URL_DISPLAY" ]]; then RPC_URL_DISPLAY="<not configured>"; fi

echo
print_status "=== Arena Two - OG Pass Upgrade ==="
print_status "Network: \"${NETWORK:-(env)}\""
print_status "Action: \"$ACTION\""
print_status "RPC URL: \"$RPC_URL_DISPLAY\""
echo
print_warning "IMPORTANT: This will deploy a new implementation and upgrade the contract(s)."
echo

confirm_action() {
    echo
    print_warning "This will upgrade OG Pass contracts."
    print_warning "Make sure you have:"
    print_warning "1. Selected the correct network/RPC"
    print_warning "2. Sufficient funds for gas"
    print_warning "3. Updated NetworkAddresses.sol with actual contract addresses"
    echo
    read -p "Are you sure you want to proceed? (y/N): " -n 1 -r; echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        print_status "Upgrade cancelled"
        exit 0
    fi
}

if [[ "$FORCE" = false && "$DRY_RUN" = false ]]; then
    confirm_action
fi

print_status "Compiling contracts..."
forge build --force

# Function to get current gas price
get_current_gas_price() {
    local rpc_url="$1"
    local gas_price_wei=$(cast gas-price --rpc-url "$rpc_url" 2>/dev/null || echo "")
    if [[ -z "$gas_price_wei" || "$gas_price_wei" == "0" ]]; then
        echo ""
        return
    fi
    local gas_price_gwei=$(cast to-unit "$gas_price_wei" gwei 2>/dev/null || echo "")
    echo "$gas_price_gwei"
}

# Function to get recommended gas price with buffer
get_recommended_gas_price() {
    local current_price="$1"
    local buffer_percent="${2:-20}"  # 20% buffer by default
    local recommended=$(echo "$current_price * (100 + $buffer_percent) / 100" | bc -l 2>/dev/null || echo "$current_price")
    local rounded=$(printf "%.0f" "$recommended")
    # Ensure minimum gas price of 1 gwei
    if [[ "$rounded" -lt 1 ]]; then
        echo "1"
    else
        echo "$rounded"
    fi
}

GAS_ARGS=()
case "$NETWORK" in
    bscTestnet)
        # Check if manual gas price is set, otherwise use current + buffer
        if [[ -n "${BSC_GAS_PRICE_GWEI:-}" ]]; then
            GAS_PRICE_GWEI="$BSC_GAS_PRICE_GWEI"
        else
            current_gas=$(get_current_gas_price "$RPC_URL")
            if [[ -n "$current_gas" && "$current_gas" != "0" ]]; then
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
            if [[ -n "$current_gas" && "$current_gas" != "0" ]]; then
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
            if [[ -n "$current_gas" && "$current_gas" != "0" ]]; then
                print_status "Current network gas price: ${current_gas} gwei"
                recommended_gas=$(get_recommended_gas_price "$current_gas" 25)
                print_status "Recommended gas price: ${recommended_gas} gwei (25% buffer)"
                print_warning "If transactions get stuck, set ETH_GAS_PRICE_GWEI=${recommended_gas} for faster confirmation"
            else
                print_warning "Could not fetch current gas price. Using EIP-1559 with default settings."
                print_warning "If transactions get stuck, set ETH_GAS_PRICE_GWEI=20 for faster confirmation"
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

# Determine the script to run based on action
SCRIPT_PATH=""
case "$ACTION" in
  rarity)
    SCRIPT_PATH="script/ogpass/UpgradeOGPassRarity.s.sol:UpgradeOGPassRarity"
    print_status "Upgrading OG Pass Rarity contracts (Rookie & Pro)..."
    ;;
  simple)
    SCRIPT_PATH="script/ogpass/UpgradeOGPassSimple.s.sol:UpgradeOGPassSimple"
    print_status "Upgrading OG Pass Simple contract (Champion)..."
    ;;
  sale)
    SCRIPT_PATH="script/ogpass/UpgradeOGPassSale.s.sol:UpgradeOGPassSale"
    print_status "Upgrading OG Pass Sale contract..."
    ;;
esac

# Set up verification arguments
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

# Function to attempt upgrade with a given RPC URL
attempt_upgrade() {
    local rpc_url="$1"
    if [[ "$DRY_RUN" = true ]]; then
        print_status "DRY RUN: forge script $SCRIPT_PATH --rpc-url \"$rpc_url\" --broadcast ${GAS_ARGS[*]} ${VERIFY_ARGS[*]}"
        return 0
    else
        if forge script "$SCRIPT_PATH" --rpc-url "$rpc_url" --broadcast ${GAS_ARGS[@]} ${VERIFY_ARGS[@]}; then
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
    print_success "Upgrade completed successfully!"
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
