#!/usr/bin/env bash
set -euo pipefail

##
## OG Pass deployment script
##
## Usage:
##   scripts/ogpass/deploy_ogpass.sh <network> <action>
##
## Actions:
##   rarity     - Deploy OG Pass Rarity contracts (Rookie & Pro)
##   simple     - Deploy OG Pass Simple contract (Champion)
##   sale       - Deploy OG Pass Sale contract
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
    echo "  $0 testnet rarity"
    echo "  $0 --dry-run mainnet sale"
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
case "$NETWORK" in
    testnet) RPC_URL="${BSC_TESTNET_RPC_URL:-}" ;;
    mainnet) RPC_URL="${BSC_MAINNET_RPC_URL:-}" ;;
    local)   RPC_URL="http://localhost:8545" ;;
    *)       print_error "Unknown network: \"$NETWORK\""; exit 1 ;;
esac

if [[ "$NETWORK" != "local" && -z "$RPC_URL" ]]; then
    print_error "RPC URL not configured for network: \"$NETWORK\""
    print_error "Set BSC_TESTNET_RPC_URL or BSC_MAINNET_RPC_URL in your .env"
    exit 1
fi

if [[ "$DRY_RUN" = false ]]; then
    if [[ -z "${DEPLOYER_PRIVATE_KEY:-}" ]]; then
        print_error "DEPLOYER_PRIVATE_KEY is not set. Add it to your .env."
        exit 1
    fi
    if [[ "$NETWORK" != "local" && -z "${BSCSCAN_API_KEY:-}" ]]; then
        print_error "BSCSCAN_API_KEY is not set. Add it to your .env."
        exit 1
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
if [[ "$NETWORK" != "local" ]]; then
    VERIFY_ARGS=(--verify --verifier etherscan --etherscan-api-key "$BSCSCAN_API_KEY")
else
    print_warning "Local network detected: verification disabled."
fi

GAS_ARGS=()
if [[ "$NETWORK" == "testnet" ]]; then
    GAS_PRICE_GWEI=${GAS_PRICE_GWEI:-10}
    GAS_WEI=$(cast to-wei $GAS_PRICE_GWEI gwei)
    print_status "Using legacy tx with gasPrice ${GAS_PRICE_GWEI} gwei for testnet"
    GAS_ARGS=(--legacy --with-gas-price "$GAS_WEI")
fi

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

