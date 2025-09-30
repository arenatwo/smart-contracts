// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOStaking} from "../../src/contracts/ATWOStaking.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title DeployStaking
 * @notice Deploys Staking impl and initializes it
 */
contract DeployStaking is Script {

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console2.log("Deploying Staking...");
        console2.log("Deployer:", deployer);

        address atwoToken = NetworkAddresses.atwoToken();
        address stableToken = NetworkAddresses.stableToken();

        vm.startBroadcast(deployerPrivateKey);

        ATWOStaking implementation = new ATWOStaking();
        bytes memory initData = abi.encodeCall(ATWOStaking.initialize, (atwoToken, stableToken, deployer));
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), initData);
        ATWOStaking staking = ATWOStaking(address(proxy));

        vm.stopBroadcast();

        console2.log("ATWOStaking (proxy):", address(staking));
        console2.log("ATWOStaking (implementation):", address(implementation));
    }
}


