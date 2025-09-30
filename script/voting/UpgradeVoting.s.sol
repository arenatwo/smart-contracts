// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOVoting} from "../../src/contracts/ATWOVoting.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

interface IUUPS {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

/**
 * @title UpgradeVoting
 * @notice Deploy a new Voting implementation and upgrade an existing UUPS proxy to it
 */
contract UpgradeVoting is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        console2.log("Deploying new Voting implementation...");
        ATWOVoting newImpl = new ATWOVoting();
        console2.log("New implementation:", address(newImpl));

        address voting = NetworkAddresses.voting();
        console2.log("Upgrading voting:", voting);
        IUUPS(voting).upgradeToAndCall(address(newImpl), "");

        vm.stopBroadcast();
        console2.log("Upgrade done.");
    }
}
