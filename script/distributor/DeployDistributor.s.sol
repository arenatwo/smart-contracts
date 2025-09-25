// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {Distributor} from "../../src/contracts/Distributor.sol";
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

        console2.log("Deploying Distributor...");
        console2.log("Deployer:", deployer);

        address atwoToken = NetworkAddresses.atwoToken();
        address presale = NetworkAddresses.presale();

        vm.startBroadcast(deployerPrivateKey);

        Distributor implementation = new Distributor();
        bytes memory initData = abi.encodeCall(Distributor.initialize, (atwoToken, presale, deployer));
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), initData);
        Distributor distributor = Distributor(address(proxy));
        
        vm.stopBroadcast();

        console2.log("Distributor (proxy):", address(distributor));
        console2.log("Distributor (implementation):", address(implementation));
    }
}


