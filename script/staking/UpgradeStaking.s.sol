// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOStaking} from "../../src/contracts/ATWOStaking.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

interface IUUPS {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

/**
 * @title UpgradeStaking
 * @notice Deploys a new Staking implementation and upgrades a UUPS proxy to it
 */
contract UpgradeStaking is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        console2.log("Deploying new Staking implementation...");
        ATWOStaking newImpl = new ATWOStaking();
        console2.log("New implementation:", address(newImpl));

        address proxy = NetworkAddresses.staking();
        console2.log("Upgrading proxy:", proxy);
        IUUPS(proxy).upgradeToAndCall(address(newImpl), "");

        vm.stopBroadcast();

        console2.log("Upgrade done.");
    }
}


