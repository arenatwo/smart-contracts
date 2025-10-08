// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOOGPassSale} from "../../src/contracts/ATWOOGPassSale.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

contract DeployOGPassSale is Script {

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console2.log("Deploying ATWOOGPassSale...");
        console2.log("Deployer:", deployer);

        address rookiePass = NetworkAddresses.rookiePass();
        address proPass = NetworkAddresses.proPass();
        address championPass = NetworkAddresses.championPass();

        vm.startBroadcast(deployerPrivateKey);

        ATWOOGPassSale impl = new ATWOOGPassSale();
        bytes memory initData = abi.encodeCall(ATWOOGPassSale.initialize, (rookiePass, proPass, championPass, deployer));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        ATWOOGPassSale sale = ATWOOGPassSale(payable(address(proxy)));
        
        vm.stopBroadcast();

        console2.log("ATWOOGPassSale impl:", address(impl));
        console2.log("ATWOOGPassSale proxy:", address(sale));
    }
}


