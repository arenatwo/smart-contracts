// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOPresale} from "../../src/contracts/ATWOPresale.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

/**
 * @title DeployPresale
 * @notice Deploys Presale implementation and a UUPS proxy initialized with it
 */
contract DeployPresale is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console2.log("Deploying ATWOPresale (UUPS via ERC1967Proxy)...");
        console2.log("Deployer:", deployer);

        vm.startBroadcast(deployerPrivateKey);

        ATWOPresale implementation = new ATWOPresale();
        bytes memory initData = abi.encodeCall(ATWOPresale.initialize, (deployer));
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), initData);
        ATWOPresale presale = ATWOPresale(address(proxy));
        
        vm.stopBroadcast();

        console2.log("ATWOPresale (proxy):", address(presale));
        console2.log("ATWOPresale (implementation):", address(implementation));
    }
}


