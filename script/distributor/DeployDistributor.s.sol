// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {Distributor} from "../../src/contracts/Distributor.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

/**
 * @title DeployDistributor
 * @notice Deploys Distributor implementation and a UUPS proxy initialized with it
 */
contract DeployDistributor is Script {
    address public constant ATWO_TOKEN = 0xc96F9FdBA20b9689C90A46bdc1161d75f9D4fe6A; 
    address public constant PRESALE_ADDRESS = 0x46caf401f69249F81f50fe3121Ce3b9dc4213ebE;

    function run() external {
        uint256 pk = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(pk);

        console2.log("Deploying Distributor (UUPS via ERC1967Proxy)...");
        console2.log("Deployer:", deployer);

        vm.startBroadcast(pk);
        Distributor implementation = new Distributor();
        bytes memory initData = abi.encodeCall(Distributor.initialize, (ATWO_TOKEN, PRESALE_ADDRESS, deployer));
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), initData);
        Distributor distributor = Distributor(address(proxy));
        vm.stopBroadcast();

        console2.log("Distributor (proxy):", address(distributor));
        console2.log("Distributor (implementation):", address(implementation));
    }
}


