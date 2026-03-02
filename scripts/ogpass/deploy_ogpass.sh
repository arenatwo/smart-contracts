#!/usr/bin/env bash
set -euo pipefail

##
## OG Pass deployment script
##
## Usage:
##   scripts/ogpass/deploy_ogpass.sh <network> <action>
##
## Networks:
##   ethMainnet - Ethereum Mainnet
##   baseSepolia - Base Sepolia
##   baseMainnet - Base Mainnet
##
## Actions:
##   rarity     - Deploy OG Pass Rarity contracts (Rookie & Pro)
##   simple     - Deploy OG Pass Simple contract (Champion)
##   sale       - Deploy OG Pass Sale contract
##
## Notes:
## - Private key: DEPLOYER_PRIVATE_KEY
## - RPC URLs: ETH_MAINNET_RPC_URL / BASE_SEPOLIA_RPC_URL / BASE_MAINNET_RPC_URL
## - Gas settings: EIP-1559 for Ethereum, EIP-1559 for Base
## - Base gas price: 3 gwei (mainnet), 10 gwei (testnet) - override with GAS_PRICE_GWEI
## - Ethereum gas: Auto EIP-1559 or manual with ETH_GAS_PRICE_GWEI
## - Optional: Set ETH_GAS_LIMIT for custom gas limit on Ethereum
## - Optional: Set ETH_GAS_PRICE_GWEI for fixed gas price on Ethereum (overrides EIP-1559)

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
    echo "Environment Variables:"
    echo "  ETH_GAS_PRICE_GWEI    - Fixed gas price for Ethereum (overrides EIP-1559)"
    echo "  BASE_GAS_PRICE_GWEI    - Fixed gas price for Base networks"
    echo "  ETH_GAS_LIMIT         - Custom gas limit for Ethereum"
    echo "  GAS_PRICE_GWEI        - Legacy gas price for Base (fallback)"
    echo
    echo "Examples:"
    echo "  $0 baseSepolia rarity"
    echo "  $0 --dry-run ethMainnet sale"
    echo "  $0 baseMainnet simple"
    echo "  ETH_GAS_PRICE_GWEI=25 $0 ethMainnet simple  # Use 25 gwei for Ethereum"
    echo "  BASE_GAS_PRICE_GWEI=5 $0 baseMainnet rarity   # Use 5 gwei for Base"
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
    baseSepolia) 
        RPC_URL="${BASE_SEPOLIA_RPC_URL:-}"
        VERIFIER="etherscan"
        API_KEY_VAR="BASESCAN_API_KEY"
        ;;
    baseMainnet) 
        RPC_URL="${BASE_MAINNET_RPC_URL:-}"
        VERIFIER="etherscan"
        API_KEY_VAR="BASESCAN_API_KEY"
        ;;
    local)   
        RPC_URL="http://localhost:8545"
        VERIFIER=""
        API_KEY_VAR=""
        ;;
    *)       
        print_error "Unknown network: \"$NETWORK\""
        print_error "Supported networks: ethMainnet, baseSepolia, baseMainnet, local"
        exit 1 
        ;;
esac

if [[ "$NETWORK" != "local" && -z "$RPC_URL" ]]; then
    print_error "RPC URL not configured for network: \"$NETWORK\""
    case "$NETWORK" in
        ethMainnet) print_error "Set ETH_MAINNET_RPC_URL in your .env" ;;
        baseSepolia) print_error "Set BASE_SEPOLIA_RPC_URL in your .env" ;;
        baseMainnet) print_error "Set BASE_MAINNET_RPC_URL in your .env" ;;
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
    baseSepolia)
        # Check if manual gas price is set, otherwise use current + buffer
        if [[ -n "${BASE_GAS_PRICE_GWEI:-}" ]]; then
            GAS_PRICE_GWEI="$BASE_GAS_PRICE_GWEI"
        else
            current_gas=$(get_current_gas_price "$RPC_URL")
            if [[ "$current_gas" != "0" && "$current_gas" -gt 0 ]]; then
                recommended_gas=$(get_recommended_gas_price "$current_gas" 30)
                GAS_PRICE_GWEI=${recommended_gas:-10}
                print_status "Current Base Sepolia gas: ${current_gas} gwei, using ${GAS_PRICE_GWEI} gwei (30% buffer)"
            else
                GAS_PRICE_GWEI=${GAS_PRICE_GWEI:-10}
                print_status "Using default gas price: ${GAS_PRICE_GWEI} gwei for Base Sepolia"
            fi
        fi
        GAS_WEI=$(cast to-wei $GAS_PRICE_GWEI gwei)
        print_status "Using legacy tx with gasPrice ${GAS_PRICE_GWEI} gwei for Base Sepolia"
        GAS_ARGS=(--legacy --with-gas-price "$GAS_WEI")
        ;;
    baseMainnet)
        # Check if manual gas price is set, otherwise use current + buffer
        if [[ -n "${BASE_GAS_PRICE_GWEI:-}" ]]; then
            GAS_PRICE_GWEI="$BASE_GAS_PRICE_GWEI"
        else
            current_gas=$(get_current_gas_price "$RPC_URL")
            if [[ "$current_gas" != "0" && "$current_gas" -gt 0 ]]; then
                recommended_gas=$(get_recommended_gas_price "$current_gas" 20)
                GAS_PRICE_GWEI=${recommended_gas:-3}
                print_status "Current Base mainnet gas: ${current_gas} gwei, using ${GAS_PRICE_GWEI} gwei (20% buffer)"
            else
                GAS_PRICE_GWEI=${GAS_PRICE_GWEI:-3}
                print_status "Using default gas price: ${GAS_PRICE_GWEI} gwei for Base mainnet"
            fi
        fi
        GAS_WEI=$(cast to-wei $GAS_PRICE_GWEI gwei)
        print_status "Using legacy tx with gasPrice ${GAS_PRICE_GWEI} gwei for Base mainnet"
        print_status "Note: Base uses EIP-1559 transactions"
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

run_script() {
    local script_name="$1"
    local description="$2"
    local max_retries="${3:-3}"
    local retry_count=0
    
    print_status "$description"
    
    if [[ "$DRY_RUN" = true ]]; then
        print_status "DRY RUN: forge script \"$script_name\" --rpc-url \"$RPC_URL\" --broadcast ${GAS_ARGS[*]} ${VERIFY_ARGS[*]} -vvv"
        return 0
    fi
    
    while [[ $retry_count -lt $max_retries ]]; do
        print_status "Attempt $((retry_count + 1))/$max_retries"
        
        if forge script "$script_name" \
            --rpc-url "$RPC_URL" \
            --broadcast ${GAS_ARGS[@]} ${VERIFY_ARGS[@]} -vvv; then
            print_success "$description completed successfully"
            return 0
        else
            retry_count=$((retry_count + 1))
            if [[ $retry_count -lt $max_retries ]]; then
                print_warning "Deployment failed, retrying in 10 seconds... (attempt $retry_count/$max_retries)"
                sleep 10
                
                # Increase gas price for retry if using manual gas
                if [[ "$NETWORK" == "ethMainnet" && -n "${ETH_GAS_PRICE_GWEI:-}" ]]; then
                    local current_gas="$ETH_GAS_PRICE_GWEI"
                    local new_gas=$((current_gas + 5))  # Increase by 5 gwei
                    print_status "Increasing gas price to ${new_gas} gwei for retry"
                    ETH_GAS_PRICE_GWEI="$new_gas"
                    GAS_WEI=$(cast to-wei $new_gas gwei)
                    GAS_ARGS=(--legacy --with-gas-price "$GAS_WEI")
                fi
            else
                print_error "$description failed after $max_retries attempts"
                return 1
            fi
        fi
    done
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

