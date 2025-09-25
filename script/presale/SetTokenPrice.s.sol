// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {Presale} from "../../src/contracts/Presale.sol";

/**
 * @title SetTokenPrice
 * @notice Batch update for Presale.pricePerATWO mapping for multiple tokens
 * @dev Intended to be run multiple times as prices are adjusted
 */
contract SetTokenPrice is Script {
    // Update per network before running
    address public constant PRESALE_ADDRESS = 0x0000000000000000000000000000000000000000;

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console2.log("Configuring Presale.pricePerATWO...");
        console2.log("Deployer:", deployer);
        console2.log("Presale:", PRESALE_ADDRESS);

        // Define tokens and prices here (token units per 1 ATWO). Keep arrays same length.
        address[] memory tokens = new address[](0);
        uint256[] memory prices = new uint256[](0);

        require(tokens.length == prices.length, "length mismatch");
        if (PRESALE_ADDRESS == address(0)) {
            console2.log("PRESALE_ADDRESS is zero; aborting to prevent misfire.");
            return;
        }

        Presale presale = Presale(PRESALE_ADDRESS);

        vm.startBroadcast(deployerPrivateKey);

        for (uint256 i = 0; i < tokens.length; i++) {
            presale.setTokenPrice(tokens[i], prices[i]);
            console2.log("setTokenPrice", tokens[i], prices[i]);
        }
        
        vm.stopBroadcast();
    }
}


