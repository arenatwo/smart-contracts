// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOVesting} from "../../src/contracts/ATWOVesting.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

contract DeployVesting is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        address token = NetworkAddresses.atwoToken();

        console2.log("Deploying ATWOVesting...");
        console2.log("Deployer:", deployer);
        console2.log("Token:", token);

        vm.startBroadcast(deployerPrivateKey);

        ATWOVesting impl = new ATWOVesting();
        bytes memory initData = abi.encodeCall(ATWOVesting.initialize, (token, deployer));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        ATWOVesting vesting = ATWOVesting(address(proxy));

        vm.stopBroadcast();

        console2.log("ATWOVesting impl:", address(impl));
        console2.log("ATWOVesting proxy:", address(vesting));
    }
}


