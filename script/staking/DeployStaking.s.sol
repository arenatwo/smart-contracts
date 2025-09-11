// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script, console} from "forge-std/Script.sol";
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

        console.log("Deploying Staking...");
        console.log("Deployer:", deployer);

        vm.startBroadcast(pk);

        Staking staking = new Staking();
        staking.initialize(ARENA_TWO_TOKEN, STABLE_TOKEN, deployer);

        vm.stopBroadcast();

        console.log("Staking:", address(staking));
    }
}


