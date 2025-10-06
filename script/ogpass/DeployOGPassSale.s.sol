// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOOGPassSale} from "../../src/contracts/ATWOOGPassSale.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract DeployOGPassSale is Script {
    address public constant RARITY_A = address(0); // set deployed Rarity A proxy
    address public constant RARITY_B = address(0); // set deployed Rarity B proxy
    address public constant SIMPLE = address(0);   // set deployed Simple proxy

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console2.log("Deploying ATWOOGPassSale...");
        console2.log("Deployer:", deployer);

        vm.startBroadcast(deployerPrivateKey);

        ATWOOGPassSale impl = new ATWOOGPassSale();
        bytes memory initData = abi.encodeCall(ATWOOGPassSale.initialize, (RARITY_A, RARITY_B, SIMPLE, deployer));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        ATWOOGPassSale sale = ATWOOGPassSale(address(proxy));
        
        vm.stopBroadcast();

        console2.log("ATWOOGPassSale impl:", address(impl));
        console2.log("ATWOOGPassSale proxy:", address(sale));
    }
}


