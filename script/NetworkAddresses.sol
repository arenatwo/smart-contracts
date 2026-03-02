// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/// @title NetworkAddresses
/// @notice Centralized on-chain address registry per network using block.chainid
/// @dev chainid 1 = Ethereum mainnet
/// @dev chainid 84532 = Base Sepolia testnet
/// @dev chainid 8453 = Base mainnet
library NetworkAddresses {
    error UnsupportedChain(uint256 chainId);

    function rookiePass() internal view returns (address) {
        if (block.chainid == 1) return 0xDAafB1E51517920CF42dA549F83A190a8F6A194B;
        if (block.chainid == 84532) return 0x8c0777768ceB6e9f3Fc4504034703020CcdD144C;
        if (block.chainid == 8453) return address(0);

        revert UnsupportedChain(block.chainid);
    }

    function proPass() internal view returns (address) {
        if (block.chainid == 1) return 0x20181e8e16b0a51B0d382128B4C04Ffce5BF7d0C;
        if (block.chainid == 84532) return 0x78B31D6676249d7514f1EE0595cAc688e0b9C635;
        if (block.chainid == 8453) return address(0);

        revert UnsupportedChain(block.chainid);
    }

    function championPass() internal view returns (address) {
        if (block.chainid == 1) return 0x29915eDaDd3358c0C21834ee818709e9c77F3A94;
        if (block.chainid == 84532) return 0xdF572Acf9099054246E2E1d421F6b228ac1c69d4;
        if (block.chainid == 8453) return 0x27813F7EF9A5A65966641356db1D075AD5A871F6;

        revert UnsupportedChain(block.chainid);
    }

    function ogPassSale() internal view returns (address) {
        if (block.chainid == 1) return 0x61BcC978729FFB885c3a957af6CBEaBB237e9aEE;
        if (block.chainid == 84532) return 0xFde75179cd0b2999f81989E3F38a21C32BA59B7f;
        if (block.chainid == 8453) return address(0);

        revert UnsupportedChain(block.chainid);
    }

    function atwoToken() internal view returns (address) {
        if (block.chainid == 1) return address(0);
        if (block.chainid == 84532) return 0xc96F9FdBA20b9689C90A46bdc1161d75f9D4fe6A;
        if (block.chainid == 8453) return 0x499D35eBE6cEe9B2Ac35Fd003fcBbeeB9CFc7B32;

        revert UnsupportedChain(block.chainid);
    }

    function stableToken() internal view returns (address) {
        if (block.chainid == 1) return address(0);
        if (block.chainid == 84532) return 0x27813F7EF9A5A65966641356db1D075AD5A871F6;
        if (block.chainid == 8453) return address(0);

        revert UnsupportedChain(block.chainid);
    }

    function staking() internal view returns (address) {
        if (block.chainid == 1) return address(0);
        if (block.chainid == 84532) return 0xB16E1aE9af6Cc69e62F9f7F33eDe9efec60B5C77;
        if (block.chainid == 8453) return address(0);

        revert UnsupportedChain(block.chainid);
    }

    function voting() internal view returns (address) {
        if (block.chainid == 1) return address(0);
        if (block.chainid == 84532) return 0x8eD81fbfC87cD0e5DdF1f1412422a345BDc142be;
        if (block.chainid == 8453) return address(0);

        revert UnsupportedChain(block.chainid);
    }

    function presale() internal view returns (address) {
        if (block.chainid == 1) return address(0);
        if (block.chainid == 84532) return 0xDFf79665c317fc175124c2fCa59dBD7d5868d30D;
        if (block.chainid == 8453) return address(0);

        revert UnsupportedChain(block.chainid);
    }

    function distributor() internal view returns (address) {
        if (block.chainid == 1) return address(0);
        if (block.chainid == 84532) return 0x1e15dB08BF6C29456a4f914047a8fA93F5676EaB;
        if (block.chainid == 8453) return address(0);

        revert UnsupportedChain(block.chainid);
    }

    function publicSale() internal view returns (address) {
        if (block.chainid == 1) return address(0);
        if (block.chainid == 84532) return address(0);
        if (block.chainid == 8453) return address(0);

        revert UnsupportedChain(block.chainid);
    }

    function vesting() internal view returns (address) {
        if (block.chainid == 1) return address(0);
        if (block.chainid == 84532) return 0xfCa407605B2b14526Fd8Fc4302AF616309a7A3aD;
        if (block.chainid == 8453) return address(0);

        revert UnsupportedChain(block.chainid);
    }
}


