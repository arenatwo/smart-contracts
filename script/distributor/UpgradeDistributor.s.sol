// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWODistributor} from "../../src/contracts/ATWODistributor.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

interface IUUPS {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

/**
 * @title UpgradeDistributor
 * @notice Deploys a new Distributor implementation and upgrades the existing UUPS proxy
 */
contract UpgradeDistributor is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        console2.log("Deploying new ATWODistributor implementation...");
        ATWODistributor newImpl = new ATWODistributor();
        console2.log("New implementation:", address(newImpl));

        address distributor = NetworkAddresses.distributor();
        console2.log("Upgrading distributor:", distributor);
        IUUPS(distributor).upgradeToAndCall(address(newImpl), "");

        vm.stopBroadcast();
        console2.log("Upgrade done.");
    }
}

