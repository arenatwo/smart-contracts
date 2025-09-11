// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script, console} from "forge-std/Script.sol";
import {Staking} from "../../src/contracts/Staking.sol";

interface IUUPS {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

/**
 * @title UpgradeStaking
 * @notice Deploys a new Staking implementation and upgrades a UUPS proxy to it
 */
contract UpgradeStaking is Script {
    address public constant STAKING_PROXY = 0x0000000000000000000000000000000000000000; // TODO set per network

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(pk);

        console.log("Deploying new Staking implementation...");
        Staking newImpl = new Staking();
        console.log("New implementation:", address(newImpl));

        console.log("Upgrading proxy:", STAKING_PROXY);
        IUUPS(STAKING_PROXY).upgradeToAndCall(address(newImpl), "");

        vm.stopBroadcast();

        console.log("Upgrade done.");
    }
}


