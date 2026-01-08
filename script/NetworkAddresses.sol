// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

/// @title NetworkAddresses
/// @notice Centralized on-chain address registry per network using block.chainid
/// @dev chainid 97    = BSC Testnet
/// @dev chainid 56    = BSC Mainnet
/// @dev chainid 84532 = Base Sepolia Testnet
/// @dev chainid 8453  = Base Mainnet
library NetworkAddresses {
    error UnsupportedChain(uint256 chainId);

    function atwoToken() internal view returns (address) {
        if (block.chainid == 97) return 0xc96F9FdBA20b9689C90A46bdc1161d75f9D4fe6A;
        if (block.chainid == 56) return 0x499D35eBE6cEe9B2Ac35Fd003fcBbeeB9CFc7B32;
        if (block.chainid == 84532) return 0x296eF24ace986928Df0983085615e3Db9CDb8B88;
        if (block.chainid == 8453) return 0x499D35eBE6cEe9B2Ac35Fd003fcBbeeB9CFc7B32;

        revert UnsupportedChain(block.chainid);
    }

    function stableToken() internal view returns (address) {
        if (block.chainid == 97) return address(0);
        if (block.chainid == 56) return address(0);
        if (block.chainid == 84532) return address(0);
        if (block.chainid == 8453) return address(0);

        revert UnsupportedChain(block.chainid);
    }

    function staking() internal view returns (address) {
        if (block.chainid == 97) return 0xB16E1aE9af6Cc69e62F9f7F33eDe9efec60B5C77;
        if (block.chainid == 56) return 0x88cB14B2c20aDd43AF3e1C14c28a5A605D0FB8f1;
        if (block.chainid == 84532) return 0x102bB7E3779FFe82A7fA01953ecA680Ebb7C9A14;
        if (block.chainid == 8453) return 0x32fA969Be950AE9f6434F5676bEf7C898566b7F2;

        revert UnsupportedChain(block.chainid);
    }

    function voting() internal view returns (address) {
        if (block.chainid == 97) return 0x8eD81fbfC87cD0e5DdF1f1412422a345BDc142be;
        if (block.chainid == 56) return 0xb17d4E30f3869128c9B163419f5b91d4004d1D0A;
        if (block.chainid == 84532) return 0x3F9f2D7A66ca15D763EEb25D699e976Cd817454D;
        if (block.chainid == 8453) return 0xF095417d80a623cd09d163afa99d70a7F4F5f828;

        revert UnsupportedChain(block.chainid);
    }

    function presale() internal view returns (address) {
        if (block.chainid == 97) return 0x9b702f2155A8699a136e1D196628213a56a26D57;
        if (block.chainid == 56) return 0x20181e8e16b0a51B0d382128B4C04Ffce5BF7d0C;
        if (block.chainid == 84532) return 0xf8b6c3F0A8a82D19E82362f5b2cbB3ceD074c618;
        if (block.chainid == 8453) return 0xD34b39A6A7EFc0eC6a32A70CE52ad4A542555F7E;

        revert UnsupportedChain(block.chainid);
    }

    function distributor() internal view returns (address) {
        if (block.chainid == 97) return 0x7Ba0476DCb28b22f586AfAbb14f18BE8E9fA75Db;
        if (block.chainid == 56) return 0x9D3d1358Acb2B6dC0df5e5f6a4F03FDE4983d021;
        if (block.chainid == 84532) return 0xb4eEd3758e40366a8146dA0FF6b7406d74c359E5;
        if (block.chainid == 8453) return 0x93B2a2816ACC26a873Bff50Ad62ff144ecb5A686;

        revert UnsupportedChain(block.chainid);
    }

    function publicSale() internal view returns (address) {
        if (block.chainid == 97) return 0xf2276138A374369c3Ea23b5CE4C4eF9B78ae8e48;
        if (block.chainid == 56) return address(0);
        if (block.chainid == 84532) return 0xdbe876869D6a8CfeB39ecad3281171ce1b24B44b;
        if (block.chainid == 8453) return 0xBE2a8D116aEa5a320AeD39111E01722527fA6f1D;

        revert UnsupportedChain(block.chainid);
    }

    function vesting() internal view returns (address) {
        if (block.chainid == 97) return 0xfCa407605B2b14526Fd8Fc4302AF616309a7A3aD;
        if (block.chainid == 56) return address(0);
        if (block.chainid == 84532) return 0x8404E1b568637ca0D1d3803d9269c1DbE5f1caE4;
        if (block.chainid == 8453) return 0xB231e81acAF919189eCDd3D80dB353426841A7AA;

        revert UnsupportedChain(block.chainid);
    }
}


