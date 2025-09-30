// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOPresale} from "../../src/contracts/ATWOPresale.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title SetTokenPrice
 * @notice Batch update for ATWOPresale.pricePerATWO mapping for multiple tokens
 * @dev Intended to be run multiple times as prices are adjusted
 */
contract SetTokenPrice is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        address presaleAddr = NetworkAddresses.presale();

        console2.log("Configuring ATWOPresale.pricePerATWO...");
        console2.log("Deployer:", deployer);
        console2.log("ATWOPresale:", presaleAddr);

        // Define tokens and prices (token units per 1 ATWO).
        address[] memory tokens = new address[](2);
        tokens[0] = 0x27813F7EF9A5A65966641356db1D075AD5A871F6;
        tokens[1] = 0xc96F9FdBA20b9689C90A46bdc1161d75f9D4fe6A;

        uint256[] memory prices = new uint256[](2);
        prices[0] = 1e18;
        prices[1] = 1e18;

        ATWOPresale presale = ATWOPresale(presaleAddr);

        vm.startBroadcast(deployerPrivateKey);

        for (uint256 i = 0; i < tokens.length; i++) {
            presale.setTokenPrice(tokens[i], prices[i]);
            console2.log("setTokenPrice", tokens[i], prices[i]);
        }
        
        vm.stopBroadcast();
    }
}


