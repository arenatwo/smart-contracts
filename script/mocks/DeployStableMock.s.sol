// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {MockERC20} from "../../test/mocks/MockERC20.sol";

contract DeployStableMock is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address owner = vm.addr(deployerPrivateKey);

        vm.startBroadcast(deployerPrivateKey);

        MockERC20 stable = new MockERC20("MockUSDC", "mUSDC", owner);

        vm.stopBroadcast();

        console2.log("MockERC20 deployed");
        console2.log("address:", address(stable));
        console2.log("owner:", stable.owner());
    }
}


