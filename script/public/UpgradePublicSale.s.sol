// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOPublicSale} from "../../src/contracts/ATWOPublicSale.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

interface IUUPS {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

contract UpgradePublicSale is Script {
    function run() external {
        uint256 pk = vm.envUint("DEPLOYER_PRIVATE_KEY");
        vm.startBroadcast(pk);

        console2.log("Deploying new PublicSale implementation...");
        ATWOPublicSale newImpl = new ATWOPublicSale();
        console2.log("New implementation:", address(newImpl));

        address sale = NetworkAddresses.publicSale();
        console2.log("Upgrading PublicSale:", sale);
        IUUPS(sale).upgradeToAndCall(address(newImpl), "");

        vm.stopBroadcast();
        console2.log("Upgrade done.");
    }
}
