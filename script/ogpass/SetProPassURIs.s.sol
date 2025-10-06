// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {IATWOOGPassRarity} from "../../src/interfaces/IATWOOGPassRarity.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title SetProPassURIs
 * @dev Script to set rarity URIs for Pro Pass (ATWOOGPassRarity)
 */
contract SetProPassURIs is Script {
    
    // Hardcoded URIs for Pro Pass
    string public constant COMMON_URI = "ipfs://bafkreiaid6youqtyy6wmpniduv2xsdmiwlvwmaysuediyzv3y33jjs6emq";
    string public constant RARE_URI = "ipfs://bafkreifq5wex2ujej5knnhvto6twnqueh5p6uy3pwbanylvms37e7je6xq";
    string public constant LEGENDARY_URI = "ipfs://bafkreihcusimed7qsbzwyalrcuklnjsfncaozafvv7zlbf2fzvzqxf4zym";
    
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);
        
        address proPassAddress = NetworkAddresses.proPass();
        require(proPassAddress != address(0), "Pro Pass not deployed");
        
        IATWOOGPassRarity proPass = IATWOOGPassRarity(proPassAddress);
        
        console2.log("Setting Pro Pass URIs...");
        console2.log("Deployer:", deployer);
        console2.log("Pro Pass:", proPassAddress);
        console2.log("Common URI:", COMMON_URI);
        console2.log("Rare URI:", RARE_URI);
        console2.log("Legendary URI:", LEGENDARY_URI);
        
        vm.startBroadcast(deployerPrivateKey);
        
        proPass.setRarityURI(IATWOOGPassRarity.Rarity.COMMON, COMMON_URI);
        proPass.setRarityURI(IATWOOGPassRarity.Rarity.RARE, RARE_URI);
        proPass.setRarityURI(IATWOOGPassRarity.Rarity.LEGENDARY, LEGENDARY_URI);
        
        vm.stopBroadcast();
        
        console2.log("Pro Pass URIs set successfully!");
    }
}
