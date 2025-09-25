// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {StableCoinMock} from "./StableCoinMock.sol";

contract DeployStableMock is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address owner = vm.addr(deployerPrivateKey);

        vm.startBroadcast(deployerPrivateKey);

        StableCoinMock stable = new StableCoinMock("MockUSD", "mUSD", owner);

        vm.stopBroadcast();

        console2.log("StableCoinMock deployed");
        console2.log("address:", address(stable));
        console2.log("owner:", stable.owner());
    }
}


