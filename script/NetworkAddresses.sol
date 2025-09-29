// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/// @title NetworkAddresses
/// @notice Centralized on-chain address registry per network using block.chainid
library NetworkAddresses {
    error UnsupportedChain(uint256 chainId);

    function atwoToken() internal view returns (address) {
        if (block.chainid == 97) return 0xc96F9FdBA20b9689C90A46bdc1161d75f9D4fe6A; 
        if (block.chainid == 56) return address(0); 
        
        revert UnsupportedChain(block.chainid);
    }

    function stableToken() internal view returns (address) {
        if (block.chainid == 97) return 0x27813F7EF9A5A65966641356db1D075AD5A871F6;
        if (block.chainid == 56) return address(0);

        revert UnsupportedChain(block.chainid);
    }

    function staking() internal view returns (address) {
        if (block.chainid == 97) return 0x26bcc5C474F39c66c3529EE44150AC6173D8AB72;
        if (block.chainid == 56) return address(0);

        revert UnsupportedChain(block.chainid);
    }

    function voting() internal view returns (address) {
        if (block.chainid == 97) return 0x9cf0b05E4643Bb9b201aDF7bd47c2f212F78600c;
        if (block.chainid == 56) return address(0);

        revert UnsupportedChain(block.chainid);
    }

    function presale() internal view returns (address) {
        if (block.chainid == 97) return 0xDFf79665c317fc175124c2fCa59dBD7d5868d30D;
        if (block.chainid == 56) return address(0);

        revert UnsupportedChain(block.chainid);
    }

    function distributor() internal view returns (address) {
        if (block.chainid == 97) return 0x1e15dB08BF6C29456a4f914047a8fA93F5676EaB;
        if (block.chainid == 56) return address(0);

        revert UnsupportedChain(block.chainid);
    }

    function publicSale() internal view returns (address) {
        if (block.chainid == 97) return address(0);
        if (block.chainid == 56) return address(0);

        revert UnsupportedChain(block.chainid);
    }
}


