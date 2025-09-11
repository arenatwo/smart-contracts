#!/usr/bin/env bash
set -euo pipefail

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
    echo "NETWORK_ALIAS must exist in foundry.toml [rpc_endpoints] (e.g., sepolia, mainnet, local)."
    echo "If omitted, Foundry will use ETH_RPC_URL from .env."
    echo
    echo "Examples:"
    echo "  $0 sepolia"
    echo "  $0 --dry-run"
}

# Dependencies
command -v forge >/dev/null 2>&1 || { print_error "forge not found. Install Foundry (foundryup)."; exit 1; }

# Load .env for validation if present (Foundry loads it automatically at runtime)
if [[ -f .env ]]; then
    set -a; source .env; set +a
else
    print_warning ".env not found. Proceeding if foundry.toml endpoints and PRIVATE_KEY are configured."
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

RPC_ARG=()
if [[ -n "$NETWORK" ]]; then
    RPC_ARG=(--rpc-url "$NETWORK")
fi

if [[ "$DRY_RUN" = false ]]; then
    if [[ -z "${PRIVATE_KEY:-}" ]]; then
        print_error "PRIVATE_KEY is not set. Add it to your .env."
        exit 1
    fi
fi

if [[ "$FORCE" = false ]]; then
    echo
    print_warning "About to configure Staking parameters (stable token, membership price)."
    read -p "Proceed? (y/N): " -n 1 -r; echo
    if [[ ! $REPLY =~ ^[Yy]$ ]]; then print_status "Cancelled"; exit 0; fi
fi

print_status "Compiling contracts..."
forge build --force

print_status "Executing configuration..."
if [[ "$DRY_RUN" = true ]]; then
    print_status "DRY RUN: forge script script/staking/ConfigureStaking.s.sol:ConfigureStaking ${RPC_ARG[*]} --broadcast -vvv"
else
    forge script script/staking/ConfigureStaking.s.sol:ConfigureStaking \
        "${RPC_ARG[@]}" \
        --broadcast -vvv
fi

print_success "Staking configuration finished."


