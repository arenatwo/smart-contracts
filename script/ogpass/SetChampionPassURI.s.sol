// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {IATWOOGPassSimple} from "../../src/interfaces/IATWOOGPassSimple.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title SetChampionPassURI
 * @dev Script to set base URI for Champion Pass (ATWOOGPassSimple)
 */
contract SetChampionPassURI is Script {
    
    // Hardcoded base URI for Champion Pass
    string public constant BASE_URI = "ipfs://bafkreie3yftp4gi7p7wnh5esq55t3vwlysth5r3yq6b3ktj2ykplrsf3ve";
    
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);
        
        address championPassAddress = NetworkAddresses.championPass();
        require(championPassAddress != address(0), "Champion Pass not deployed");
        
        IATWOOGPassSimple championPass = IATWOOGPassSimple(championPassAddress);
        
        console2.log("Setting Champion Pass base URI...");
        console2.log("Deployer:", deployer);
        console2.log("Champion Pass:", championPassAddress);
        console2.log("Base URI:", BASE_URI);
        
        vm.startBroadcast(deployerPrivateKey);
        
        championPass.setBaseURI(BASE_URI);
        
        vm.stopBroadcast();
        
        console2.log("Champion Pass base URI set successfully!");
    }
}
