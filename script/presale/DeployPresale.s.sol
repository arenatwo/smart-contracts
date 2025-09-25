// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {Presale} from "../../src/contracts/Presale.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

/**
 * @title DeployPresale
 * @notice Deploys Presale implementation and a UUPS proxy initialized with it
 */
contract DeployPresale is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console2.log("Deploying Presale (UUPS via ERC1967Proxy)...");
        console2.log("Deployer:", deployer);

        vm.startBroadcast(deployerPrivateKey);

        Presale implementation = new Presale();
        bytes memory initData = abi.encodeCall(Presale.initialize, (deployer));
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), initData);
        Presale presale = Presale(address(proxy));
        
        vm.stopBroadcast();

        console2.log("Presale (proxy):", address(presale));
        console2.log("Presale (implementation):", address(implementation));
    }
}


