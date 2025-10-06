// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOOGPassSimple} from "../../src/contracts/ATWOOGPassSimple.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

/**
 * @title DeployOGPassSimple
 * @dev Script to deploy ATWOOGPassSimple contract (Champion)
 */
contract DeployOGPassSimple is Script {
    
    // Hardcoded parameters for Champion Pass
    string public constant CHAMPION_NAME = "ATWO OG Champion Pass";
    string public constant CHAMPION_SYMBOL = "ATWOCP";
    uint256 public constant CHAMPION_MAX_SUPPLY = 10;
    
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);
        
        console2.log("Deploying ATWOOGPassSimple contract...");
        console2.log("Deployer:", deployer);
        
        vm.startBroadcast(deployerPrivateKey);
        
        // Deploy implementation
        ATWOOGPassSimple impl = new ATWOOGPassSimple();
        
        // Deploy Champion Pass
        bytes memory initChampion = abi.encodeCall(
            ATWOOGPassSimple.initialize,
            (CHAMPION_NAME, CHAMPION_SYMBOL, CHAMPION_MAX_SUPPLY, deployer)
        );
        ERC1967Proxy proxyChampion = new ERC1967Proxy(address(impl), initChampion);
        ATWOOGPassSimple championPass = ATWOOGPassSimple(address(proxyChampion));
        
        vm.stopBroadcast();
        
        console2.log("Deployment completed!");
        console2.log("Implementation:", address(impl));
        console2.log("Champion Pass:", address(championPass));
    }
}
