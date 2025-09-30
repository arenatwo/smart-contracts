// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWODistributor} from "../../src/contracts/ATWODistributor.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title DeployDistributor
 * @notice Deploys Distributor implementation and a UUPS proxy initialized with it
 */
contract DeployDistributor is Script {

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console2.log("Deploying ATWODistributor...");
        console2.log("Deployer:", deployer);

        address atwoToken = NetworkAddresses.atwoToken();
        address presale = NetworkAddresses.presale();

        vm.startBroadcast(deployerPrivateKey);

        ATWODistributor implementation = new ATWODistributor();
        bytes memory initData = abi.encodeCall(ATWODistributor.initialize, (atwoToken, presale, deployer));
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), initData);
        ATWODistributor distributor = ATWODistributor(address(proxy));
        
        vm.stopBroadcast();

        console2.log("ATWODistributor (proxy):", address(distributor));
        console2.log("ATWODistributor (implementation):", address(implementation));
    }
}


