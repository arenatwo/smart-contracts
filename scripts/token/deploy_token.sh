#!/usr/bin/env bash
set -euo pipefail

##
## Token deployment script
##
## Usage:

## Networks:
##   bsc_testnet  - BSC Testnet
##   bsc          - BSC Mainnet
##   base_testnet - Base Sepolia Testnet
##   base         - Base Mainnet
##
##   scripts/token/deploy_token.sh <network>
##
## Notes:
## - Private key: DEPLOYER_PRIVATE_KEY
## - BSC gas price: 3 gwei (bsc), 10 gwei (bsc_testnet) - override with GAS_PRICE_GWEI
## - Base uses EIP-1559 (no legacy transactions needed)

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
    echo "  GAS_PRICE_GWEI    - Fixed gas price for BSC networks"
    echo
    echo "Examples:"
    echo "  $0 base_testnet"
    echo "  GAS_PRICE_GWEI=5 $0 bsc"
}

# Dependencies
command -v forge >/dev/null 2>&1 || { print_error "forge not found. Install Foundry (foundryup)."; exit 1; }

# Load .env for validation if present (Foundry loads it automatically at runtime)
if [[ -f .env ]]; then
    set -a; source .env; set +a
else
    print_warning ".env not found. Proceeding if foundry.toml endpoints and DEPLOYER_PRIVATE_KEY are configured."
fi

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

if [[ -z "$NETWORK" ]]; then
    print_error "Network must be specified"
    show_help; exit 1
fi

RPC_URL=""
VERIFIER_KEY_VAR=""
case "$NETWORK" in
    bsc_testnet)      RPC_URL="${BSC_TESTNET_RPC_URL:-}"; VERIFIER_KEY_VAR="ETHERSCAN_API_KEY" ;;
    bsc)      RPC_URL="${BSC_MAINNET_RPC_URL:-}"; VERIFIER_KEY_VAR="ETHERSCAN_API_KEY" ;;
    base_testnet) RPC_URL="${BASE_TESTNET_RPC_URL:-}"; VERIFIER_KEY_VAR="ETHERSCAN_API_KEY" ;;
    base)         RPC_URL="${BASE_MAINNET_RPC_URL:-}"; VERIFIER_KEY_VAR="ETHERSCAN_API_KEY" ;;
    local)        RPC_URL="http://localhost:8545" ;;
    *)            print_error "Unknown network: \"$NETWORK\""; print_error "Supported: bsc_testnet, bsc, base_testnet, base, local"; exit 1 ;;
esac

if [[ "$NETWORK" != "local" && -z "$RPC_URL" ]]; then
    print_error "RPC URL not configured for network: \"$NETWORK\""
    exit 1
fi

if [[ "$DRY_RUN" = false ]]; then
    if [[ -z "${DEPLOYER_PRIVATE_KEY:-}" ]]; then
        print_error "DEPLOYER_PRIVATE_KEY is not set. Add it to your .env."
        exit 1
    fi
    if [[ "$NETWORK" != "local" ]]; then
        if [[ -n "$VERIFIER_KEY_VAR" && -z "${!VERIFIER_KEY_VAR:-}" ]]; then
            print_error "$VERIFIER_KEY_VAR is not set. Add it to your .env."
            exit 1
        fi
    fi
fi

# Display deployment information
RPC_URL_DISPLAY="$RPC_URL"
if [[ -z "$RPC_URL_DISPLAY" ]]; then RPC_URL_DISPLAY="<not configured>"; fi

echo
print_status "=== Arena Two - Token Deployment ==="
print_status "Network: \"${NETWORK:-(env)}\""
print_status "RPC URL: \"$RPC_URL_DISPLAY\""
echo
print_warning "IMPORTANT: Review DeployToken.s.sol parameters and ensure sufficient gas."
echo

confirm_action() {
    echo
    print_warning "This will deploy the ATWO token implementation."
    print_warning "Make sure you have:"
    print_warning "1. Reviewed constructor/script parameters"
    print_warning "2. Selected the correct network/RPC"
    print_warning "3. Sufficient funds for gas"
    echo
    read -p "Are you sure you want to proceed? (y/N): " -n 1 -r; echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then
        print_status "Deployment cancelled"
        exit 0
    fi
}

if [[ "$FORCE" = false ]]; then
    confirm_action
fi

print_status "Compiling contracts..."
forge build --force

print_status "Executing deployment..."
# Verification flags - Etherscan V2 API
VERIFY_ARGS=()
if [[ "$NETWORK" != "local" ]]; then
    # Etherscan V2 API - use --chain with numeric chainid for automatic detection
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

# Gas/tx type for testnet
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
if [[ "$DRY_RUN" = true ]]; then
    print_status "DRY RUN: forge script script/token/DeployToken.s.sol:DeployToken --rpc-url \"$RPC_URL\" --broadcast ${GAS_ARGS[*]} ${VERIFY_ARGS[*]} -vvv"
else
    forge script script/token/DeployToken.s.sol:DeployToken \
        --rpc-url "$RPC_URL" \
        --broadcast ${GAS_ARGS[@]} ${VERIFY_ARGS[@]} -vvv
fi

print_success "Token deployment finished."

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

