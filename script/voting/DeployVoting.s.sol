// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOVoting} from "../../src/contracts/ATWOVoting.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title DeployVoting
 * @notice Deploys Voting implementation and a UUPS proxy initialized with it
 */
contract DeployVoting is Script {

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console2.log("Deploying Voting...");
        console2.log("Deployer:", deployer);

        address token = NetworkAddresses.atwoToken();

        vm.startBroadcast(deployerPrivateKey);

        ATWOVoting implementation = new ATWOVoting();
        bytes memory initData = abi.encodeCall(ATWOVoting.initialize, (token, deployer));
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), initData);
        ATWOVoting voting = ATWOVoting(address(proxy));
        
        vm.stopBroadcast();

        console2.log("Voting (proxy):", address(voting));
        console2.log("Voting (implementation):", address(implementation));
    }
}
