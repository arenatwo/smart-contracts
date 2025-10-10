// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {IATWOOGPassRarity} from "../../src/interfaces/IATWOOGPassRarity.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title SetRookiePassURIs
 * @dev Script to set rarity URIs for Rookie Pass (ATWOOGPassRarity)
 */
contract SetRookiePassURIs is Script {
    
    // Hardcoded URIs for Rookie Pass
    string public constant COMMON_URI = "ipfs://bafkreidbljfpclx4kwdehbbjbnwqosbhbphs4ocxz7xozb43odt3itwk3i";
    string public constant RARE_URI = "ipfs://bafkreihghhbl2tapbwkg7757ukd6dg4f4dtpfaif4gnvju7ezl5g2yvahm";
    string public constant LEGENDARY_URI = "ipfs://bafkreihffyfqddntcg3f57n5iolyhtcsurk4lgxfp4twi7ofy332c2xyou";
    
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);
        
        address rookiePassAddress = NetworkAddresses.rookiePass();
        require(rookiePassAddress != address(0), "Rookie Pass not deployed");
        
        IATWOOGPassRarity rookiePass = IATWOOGPassRarity(rookiePassAddress);
        
        console2.log("Setting Rookie Pass URIs...");
        console2.log("Deployer:", deployer);
        console2.log("Rookie Pass:", rookiePassAddress);
        console2.log("Common URI:", COMMON_URI);
        console2.log("Rare URI:", RARE_URI);
        console2.log("Legendary URI:", LEGENDARY_URI);
        
        vm.startBroadcast(deployerPrivateKey);
        
        rookiePass.setRarityURI(IATWOOGPassRarity.Rarity.COMMON, COMMON_URI);
        rookiePass.setRarityURI(IATWOOGPassRarity.Rarity.RARE, RARE_URI);
        rookiePass.setRarityURI(IATWOOGPassRarity.Rarity.LEGENDARY, LEGENDARY_URI);
        
        vm.stopBroadcast();
        
        console2.log("Rookie Pass URIs set successfully!");
    }
}
