// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOOGPassRarity} from "../../src/contracts/ATWOOGPassRarity.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

/**
 * @title DeployOGPassRarity
 * @dev Script to deploy ATWOOGPassRarity contracts (Rookie and Pro)
 */
contract DeployOGPassRarity is Script {
    
    // Hardcoded parameters for Rookie Pass
    string public constant ROOKIE_NAME = "ATWO OG Rookie Pass";
    string public constant ROOKIE_SYMBOL = "ATWORP";
    uint256 public constant ROOKIE_MAX_SUPPLY = 1000;
    
    // Hardcoded parameters for Pro Pass
    string public constant PRO_NAME = "ATWO OG Pro Pass";
    string public constant PRO_SYMBOL = "ATWOPP";
    uint256 public constant PRO_MAX_SUPPLY = 100;
    
    // Chainlink VRF Wrapper address (BSC testnet)
    address public constant VRF_WRAPPER = 0x471506e6ADED0b9811D05B8cAc8Db25eE839Ac94; // BSC testnet VRF Wrapper
    
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);
        
        console2.log("Deploying ATWOOGPassRarity contracts...");
        console2.log("Deployer:", deployer);
        console2.log("VRF Wrapper:", VRF_WRAPPER);
        
        vm.startBroadcast(deployerPrivateKey);
        
        // Deploy implementation
        ATWOOGPassRarity impl = new ATWOOGPassRarity();
        
        // Deploy Rookie Pass
        bytes memory initRookie = abi.encodeCall(
            ATWOOGPassRarity.initialize,
            (ROOKIE_NAME, ROOKIE_SYMBOL, VRF_WRAPPER, ROOKIE_MAX_SUPPLY, deployer)
        );
        ERC1967Proxy proxyRookie = new ERC1967Proxy(address(impl), initRookie);
        ATWOOGPassRarity rookiePass = ATWOOGPassRarity(address(proxyRookie));
        
        // Deploy Pro Pass
        bytes memory initPro = abi.encodeCall(
            ATWOOGPassRarity.initialize,
            (PRO_NAME, PRO_SYMBOL, VRF_WRAPPER, PRO_MAX_SUPPLY, deployer)
        );
        ERC1967Proxy proxyPro = new ERC1967Proxy(address(impl), initPro);
        ATWOOGPassRarity proPass = ATWOOGPassRarity(address(proxyPro));
        
        vm.stopBroadcast();
        
        console2.log("Deployment completed!");
        console2.log("Implementation:", address(impl));
        console2.log("Rookie Pass:", address(rookiePass));
        console2.log("Pro Pass:", address(proPass));
    }
}
