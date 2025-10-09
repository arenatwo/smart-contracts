#!/usr/bin/env bash
set -euo pipefail

##
## Mock VRF Wrapper deployment script
##
## Usage:
##   scripts/mocks/deploy_vrf_mock.sh <network>
##
## Networks:
##   ethMainnet  - Ethereum Mainnet
##   bscTestnet - BSC Testnet
##   bscMainnet - BSC Mainnet
##
## Notes:
## - Private key: DEPLOYER_PRIVATE_KEY
## - RPC URLs: ETH_MAINNET_RPC_URL / BSC_TESTNET_RPC_URL / BSC_MAINNET_RPC_URL
## - Gas settings: EIP-1559 for Ethereum, legacy for BSC (required)
## - BSC gas price: 3 gwei (mainnet), 10 gwei (testnet) - override with GAS_PRICE_GWEI
## - Optional: Set ETH_GAS_LIMIT for custom gas limit on Ethereum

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
    echo "Examples:"
    echo "  $0 bscTestnet"
    echo "  $0 --dry-run ethMainnet"
    echo "  $0 bscMainnet"
}

# Dependencies
command -v forge >/dev/null 2>&1 || { print_error "forge not found. Install Foundry (foundryup)."; exit 1; }

# Load .env if present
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
    print_error "Network must be specified (ethMainnet|bscTestnet|bscMainnet|local)"; show_help; exit 1
fi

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
        VERIFIER="etherscan"
        API_KEY_VAR="BSCSCAN_API_KEY"
        ;;
    bscMainnet) 
        RPC_URL="${BSC_MAINNET_RPC_URL:-}"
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

if [[ "$NETWORK" != "local" && -z "$RPC_URL" ]]; then
    print_error "RPC URL not configured for network: \"$NETWORK\""
    case "$NETWORK" in
        ethMainnet) print_error "Set ETH_MAINNET_RPC_URL in your .env" ;;
        bscTestnet) print_error "Set BSC_TESTNET_RPC_URL in your .env" ;;
        bscMainnet) print_error "Set BSC_MAINNET_RPC_URL in your .env" ;;
    esac
    exit 1
fi

if [[ "$DRY_RUN" = false ]]; then
    if [[ -z "${DEPLOYER_PRIVATE_KEY:-}" ]]; then
        print_error "DEPLOYER_PRIVATE_KEY is not set. Add it to your .env."
        exit 1
    fi
fi

# Display deployment information
RPC_DISPLAY="$RPC_URL"
if [[ -z "$RPC_DISPLAY" ]]; then RPC_DISPLAY="<not configured>"; fi

echo
print_status "=== Arena Two - Mock VRF Wrapper Deployment ==="
print_status "Network: \"${NETWORK:-(env)}\""
print_status "RPC: \"$RPC_DISPLAY\""
echo
print_warning "IMPORTANT: Mock VRF Wrapper is for testing purposes only."
echo

confirm_action() {
    echo
    print_warning "This will deploy Mock VRF Wrapper to the selected network."
    print_warning "Make sure you have:"
    print_warning "1. Selected the correct network"
    print_warning "2. Sufficient funds for gas"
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

GAS_ARGS=()
case "$NETWORK" in
    bscTestnet)
        GAS_PRICE_GWEI=${GAS_PRICE_GWEI:-10}
        GAS_WEI=$(cast to-wei $GAS_PRICE_GWEI gwei)
        print_status "Using legacy tx with gasPrice ${GAS_PRICE_GWEI} gwei for BSC testnet"
        GAS_ARGS=(--legacy --with-gas-price "$GAS_WEI")
        ;;
    bscMainnet)
        GAS_PRICE_GWEI=${GAS_PRICE_GWEI:-3}
        GAS_WEI=$(cast to-wei $GAS_PRICE_GWEI gwei)
        print_status "Using legacy tx with gasPrice ${GAS_PRICE_GWEI} gwei for BSC mainnet"
        print_status "Note: BSC uses legacy transactions (no EIP-1559 support)"
        GAS_ARGS=(--legacy --with-gas-price "$GAS_WEI")
        ;;
    ethMainnet)
        print_status "Using EIP-1559 transactions for Ethereum mainnet"
        # Optional: Add custom gas settings if needed
        if [[ -n "${ETH_GAS_LIMIT:-}" ]]; then
            GAS_ARGS=(--gas-limit "$ETH_GAS_LIMIT")
            print_status "Using custom gas limit: $ETH_GAS_LIMIT"
        fi
        # No additional gas args needed for EIP-1559 by default
        ;;
    local)
        print_status "Using default gas settings for local network"
        ;;
esac

if [[ "$DRY_RUN" = true ]]; then
    print_status "DRY RUN: forge script script/mocks/DeployVRFMock.s.sol:DeployVRFMock --rpc-url \"$RPC_URL\" --broadcast ${GAS_ARGS[*]} ${VERIFY_ARGS[*]} -vvv"
else
    forge script script/mocks/DeployVRFMock.s.sol:DeployVRFMock \
        --rpc-url "$RPC_URL" \
        --broadcast ${GAS_ARGS[@]} ${VERIFY_ARGS[@]} -vvv
fi

print_success "Mock VRF Wrapper deployment finished."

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

echo
print_status "=== Next Steps ==="
print_status "1. Update your ATWOOGPassRarity contract to use the deployed Mock VRF Wrapper"
print_status "2. Use the ForceFulfillVRF script to test specific rarities:"
print_status "   REQUEST_ID=<id> RARITY=<0|1|2> forge script script/mocks/ForceFulfillVRF.s.sol --rpc-url \"$RPC_URL\" --broadcast"
print_status "   Where RARITY: 0=COMMON, 1=RARE, 2=LEGENDARY"
print_status "3. Use AutoFulfillAll script to fulfill all pending requests:"
print_status "   forge script script/mocks/AutoFulfillAll.s.sol --rpc-url \"$RPC_URL\" --broadcast"