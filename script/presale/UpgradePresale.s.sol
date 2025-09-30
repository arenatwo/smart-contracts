// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOPresale} from "../../src/contracts/ATWOPresale.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

interface IUUPS {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

/**
 * @title UpgradePresale
 * @notice Deploys a new Presale implementation and upgrades the existing UUPS proxy
 */
contract UpgradePresale is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        console2.log("Deploying new ATWOPresale implementation...");
        ATWOPresale newImpl = new ATWOPresale();
        console2.log("New implementation:", address(newImpl));

        address presale = NetworkAddresses.presale();
        console2.log("Upgrading presale:", presale);
        IUUPS(presale).upgradeToAndCall(address(newImpl), "");

        vm.stopBroadcast();
        console2.log("Upgrade done.");
    }
}



