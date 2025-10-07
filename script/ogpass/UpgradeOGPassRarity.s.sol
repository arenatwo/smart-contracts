// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOOGPassRarity} from "../../src/contracts/ATWOOGPassRarity.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title UpgradeOGPassRarity
 * @dev Script to upgrade ATWOOGPassRarity contracts (Rookie and Pro)
 * This script deploys a new implementation and upgrades both proxies
 */
contract UpgradeOGPassRarity is Script {
    
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);
        
        // Get current proxy addresses
        address rookiePassAddress = NetworkAddresses.rookiePass();
        address proPassAddress = NetworkAddresses.proPass();
        
        require(rookiePassAddress != address(0), "Rookie Pass not deployed");
        require(proPassAddress != address(0), "Pro Pass not deployed");
        
        console2.log("Upgrading ATWOOGPassRarity contracts...");
        console2.log("Deployer:", deployer);
        console2.log("Rookie Pass:", rookiePassAddress);
        console2.log("Pro Pass:", proPassAddress);
        
        vm.startBroadcast(deployerPrivateKey);
        
        // Deploy new implementation
        ATWOOGPassRarity newImpl = new ATWOOGPassRarity();
        console2.log("New implementation deployed:", address(newImpl));
        
        // Upgrade Rookie Pass
        console2.log("Upgrading Rookie Pass...");
        (bool success1, ) = rookiePassAddress.call(
            abi.encodeWithSignature("upgradeToAndCall(address,bytes)", address(newImpl), "")
        );
        require(success1, "Rookie Pass upgrade failed");
        console2.log("Rookie Pass upgraded successfully");
        
        // Upgrade Pro Pass
        console2.log("Upgrading Pro Pass...");
        (bool success2, ) = proPassAddress.call(
            abi.encodeWithSignature("upgradeToAndCall(address,bytes)", address(newImpl), "")
        );
        require(success2, "Pro Pass upgrade failed");
        console2.log("Pro Pass upgraded successfully");
        
        vm.stopBroadcast();
        
        console2.log("All upgrades completed successfully!");
        console2.log("New implementation:", address(newImpl));
    }
}
