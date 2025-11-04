// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOVesting} from "../../src/contracts/ATWOVesting.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

contract SetScheduleBatch is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        address vestingAddr = NetworkAddresses.vesting();

        address[] memory users = new address[](2);
        users[0] = 0x0000000000000000000000000000000000000000;
        users[1] = 0x0000000000000000000000000000000000000001;

        uint64[] memory startTimes = new uint64[](2);
        startTimes[0] = uint64(block.timestamp + 10);
        startTimes[1] = uint64(block.timestamp + 20);

        uint64[] memory cliffDurations = new uint64[](2);
        cliffDurations[0] = 0;
        cliffDurations[1] = 0;

        uint64[] memory vestingDurations = new uint64[](2);
        vestingDurations[0] = 100;
        vestingDurations[1] = 200;

        uint256[] memory totals = new uint256[](2);
        totals[0] = 1e18;
        totals[1] = 2e18;

        console2.log("Vesting contract:", vestingAddr);

        ATWOVesting(vestingAddr).setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);

        vm.stopBroadcast();
    }
}


