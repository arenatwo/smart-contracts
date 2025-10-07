// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOOGPassSimple} from "../../src/contracts/ATWOOGPassSimple.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title UpgradeOGPassSimple
 * @dev Script to upgrade ATWOOGPassSimple contract (Champion)
 * This script deploys a new implementation and upgrades the proxy
 */
contract UpgradeOGPassSimple is Script {
    
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);
        
        // Get current proxy address
        address championPassAddress = NetworkAddresses.championPass();
        
        require(championPassAddress != address(0), "Champion Pass not deployed");
        
        console2.log("Upgrading ATWOOGPassSimple contract...");
        console2.log("Deployer:", deployer);
        console2.log("Champion Pass:", championPassAddress);
        
        vm.startBroadcast(deployerPrivateKey);
        
        // Deploy new implementation
        ATWOOGPassSimple newImpl = new ATWOOGPassSimple();
        console2.log("New implementation deployed:", address(newImpl));
        
        // Upgrade Champion Pass
        console2.log("Upgrading Champion Pass...");
        (bool success, ) = championPassAddress.call(
            abi.encodeWithSignature("upgradeToAndCall(address,bytes)", address(newImpl), "")
        );
        require(success, "Champion Pass upgrade failed");
        console2.log("Champion Pass upgraded successfully");
        
        vm.stopBroadcast();
        
        console2.log("Upgrade completed successfully!");
        console2.log("New implementation:", address(newImpl));
    }
}
