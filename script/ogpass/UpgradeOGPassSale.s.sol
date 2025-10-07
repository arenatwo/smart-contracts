// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOOGPassSale} from "../../src/contracts/ATWOOGPassSale.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title UpgradeOGPassSale
 * @dev Script to upgrade ATWOOGPassSale contract
 * This script deploys a new implementation and upgrades the proxy
 */
contract UpgradeOGPassSale is Script {
    
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);
        
        // Get current proxy address
        address saleAddress = NetworkAddresses.ogPassSale();
        
        require(saleAddress != address(0), "OG Pass Sale not deployed");
        
        console2.log("Upgrading ATWOOGPassSale contract...");
        console2.log("Deployer:", deployer);
        console2.log("OG Pass Sale:", saleAddress);
        
        vm.startBroadcast(deployerPrivateKey);
        
        // Deploy new implementation
        ATWOOGPassSale newImpl = new ATWOOGPassSale();
        console2.log("New implementation deployed:", address(newImpl));
        
        // Upgrade OG Pass Sale
        console2.log("Upgrading OG Pass Sale...");
        (bool success, ) = saleAddress.call(
            abi.encodeWithSignature("upgradeToAndCall(address,bytes)", address(newImpl), "")
        );
        require(success, "OG Pass Sale upgrade failed");
        console2.log("OG Pass Sale upgraded successfully");
        
        vm.stopBroadcast();
        
        console2.log("Upgrade completed successfully!");
        console2.log("New implementation:", address(newImpl));
    }
}
