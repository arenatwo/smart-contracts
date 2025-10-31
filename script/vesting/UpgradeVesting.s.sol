// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
interface IUUPSUpgradableCaller {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}
import {ATWOVesting} from "../../src/contracts/ATWOVesting.sol";

contract UpgradeVesting is Script {
    function run(address proxyAddress) external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        ATWOVesting newImpl = new ATWOVesting();
        console2.log("New ATWOVesting impl:", address(newImpl));

        IUUPSUpgradableCaller(proxyAddress).upgradeToAndCall(address(newImpl), "");
        console2.log("Upgraded proxy:", proxyAddress);

        vm.stopBroadcast();
    }
}


