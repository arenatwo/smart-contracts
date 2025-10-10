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
    string public constant COMMON_URI = "ipfs://bafkreig6b5447lhk7gzdyo2l53mjggfwinxysupb5z2dn5mdtwxvqf5hda";
    string public constant RARE_URI = "ipfs://bafkreibjr7lvg2baxblf33ekakh4p6sblxcuuydulhbwhg7jlxuuxbh6gq";
    string public constant LEGENDARY_URI = "ipfs://bafkreighssmoipmke7eytemlrubexap6gvweftl26si35pecqxgcrxwery";
    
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
