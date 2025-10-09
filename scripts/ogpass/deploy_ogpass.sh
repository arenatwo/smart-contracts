#!/usr/bin/env bash
set -euo pipefail

##
## OG Pass deployment script
##
## Usage:
##   scripts/ogpass/deploy_ogpass.sh <network> <action>
##
## Networks:
##   ethMainnet  - Ethereum Mainnet
##   bscTestnet - BSC Testnet
##   bscMainnet - BSC Mainnet
##
## Actions:
##   rarity     - Deploy OG Pass Rarity contracts (Rookie & Pro)
##   simple     - Deploy OG Pass Simple contract (Champion)
##   sale       - Deploy OG Pass Sale contract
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
    echo "Usage: $0 [OPTIONS] [NETWORK_ALIAS] [ACTION]"
    echo
    echo "Options:"
    echo "  -h, --help      Show this help"
    echo "  -d, --dry-run   Print commands without executing"
    echo "  -f, --force     Skip confirmation"
    echo
    echo "Actions:"
    echo "  rarity     - Deploy OG Pass Rarity contracts (Rookie & Pro)"
    echo "  simple     - Deploy OG Pass Simple contract (Champion)"
    echo "  sale       - Deploy OG Pass Sale contract"
    echo
    echo "Examples:"
    echo "  $0 bscTestnet rarity"
    echo "  $0 --dry-run ethMainnet sale"
    echo "  $0 bscMainnet simple"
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
    if [[ "$NETWORK" != "local" && -n "$API_KEY_VAR" ]]; then
        if [[ -z "${!API_KEY_VAR:-}" ]]; then
            print_error "$API_KEY_VAR is not set. Add it to your .env."
            exit 1
        fi
    fi
fi

# Display deployment information
RPC_URL_DISPLAY="$RPC_URL"
if [[ -z "$RPC_URL_DISPLAY" ]]; then RPC_URL_DISPLAY="<not configured>"; fi

echo
print_status "=== Arena Two - OG Pass Deployment ==="
print_status "Network: \"${NETWORK:-(env)}\""
print_status "Action: \"$ACTION\""
print_status "RPC URL: \"$RPC_URL_DISPLAY\""
echo
print_warning "IMPORTANT: Review script constants and ensure sufficient gas."
echo

confirm_action() {
    echo
    print_warning "This will deploy OG Pass contracts."
    print_warning "Make sure you have:"
    print_warning "1. Set correct parameters in the deployment script"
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

run_script() {
    local script_name="$1"
    local description="$2"
    print_status "$description"
    
    if [[ "$DRY_RUN" = true ]]; then
        print_status "DRY RUN: forge script \"$script_name\" --rpc-url \"$RPC_URL\" --broadcast ${GAS_ARGS[*]} ${VERIFY_ARGS[*]} -vvv"
    else
        forge script "$script_name" \
            --rpc-url "$RPC_URL" \
            --broadcast ${GAS_ARGS[@]} ${VERIFY_ARGS[@]} -vvv
    fi
    print_success "$description completed"
}

case "$ACTION" in
    rarity)
        run_script "script/ogpass/DeployOGPassRarity.s.sol:DeployOGPassRarity" "Deploying OG Pass Rarity contracts"
        ;;
    simple)
        run_script "script/ogpass/DeployOGPassSimple.s.sol:DeployOGPassSimple" "Deploying OG Pass Simple contract"
        ;;
    sale)
        run_script "script/ogpass/DeployOGPassSale.s.sol:DeployOGPassSale" "Deploying OG Pass Sale contract"
        ;;
    *)
        print_error "Unknown action: $ACTION"
        echo "Actions: rarity, simple, sale" >&2
        exit 1
        ;;
esac


# Export deployment artifacts if operation was successful
echo
echo "[INFO] Exporting deployment artifacts..."
EXPORT_SCRIPT_PATH="${EXPORT_SCRIPT_PATH:-tools/export-deployments.js}"
if [[ -f "$EXPORT_SCRIPT_PATH" ]]; then
  node "$EXPORT_SCRIPT_PATH"
  echo -e "\033[0;32m[SUCCESS]\033[0m Deployment artifacts exported successfully!"
else
  echo -e "\033[1;33m[WARNING]\033[0m Export script not found at $EXPORT_SCRIPT_PATH, skipping artifact export"
fi

