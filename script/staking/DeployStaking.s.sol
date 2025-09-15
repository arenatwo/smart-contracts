// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {Staking} from "../../src/contracts/Staking.sol";

/**
 * @title DeployStaking
 * @notice Deploys Staking impl and initializes it
 */
contract DeployStaking is Script {
    address public constant STABLE_TOKEN = 0x0000000000000000000000000000000000000002; // TODO
    address public constant ARENA_TWO_TOKEN = 0x0000000000000000000000000000000000000002; // TODO
    uint256 public constant MEMBERSHIP_PRICE_STABLE = 500 ether;

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(pk);

        console2.log("Deploying Staking...");
        console2.log("Deployer:", deployer);

        vm.startBroadcast(pk);

        Staking staking = new Staking();
        staking.initialize(ARENA_TWO_TOKEN, STABLE_TOKEN, deployer);

        vm.stopBroadcast();

        console2.log("Staking:", address(staking));
    }
}


