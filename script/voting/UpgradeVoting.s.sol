// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {Voting} from "../../src/contracts/Voting.sol";

interface IUUPS {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

/**
 * @title UpgradeVoting
 * @notice Deploy a new Voting implementation and upgrade an existing UUPS proxy to it
 */
contract UpgradeVoting is Script {
    address public constant VOTING_PROXY = 0x3BA4ad201DB2a3bE6B0F0a0F05ae1608E7B6D733;

    function run() external {
        uint256 pk = vm.envUint("DEPLOYER_PRIVATE_KEY");
        vm.startBroadcast(pk);

        console2.log("Deploying new Voting implementation...");
        Voting newImpl = new Voting();
        console2.log("New implementation:", address(newImpl));

        console2.log("Upgrading proxy:", VOTING_PROXY);
        IUUPS(VOTING_PROXY).upgradeToAndCall(address(newImpl), "");

        vm.stopBroadcast();
        console2.log("Upgrade done.");
    }
}
