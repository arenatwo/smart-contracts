// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOVesting} from "../../src/contracts/ATWOVesting.sol";

contract SetSchedule is Script {
    function run() external {
        uint256 pk = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address proxy = vm.envAddress("VESTING_PROXY");
        address beneficiary = vm.envAddress("BENEFICIARY");
        uint64 start = uint64(vm.envUint("START_TIME"));
        uint64 cliffDuration = uint64(vm.envUint("CLIFF_DURATION"));
        uint64 vestingDuration = uint64(vm.envUint("VESTING_DURATION"));
        uint256 total = vm.envUint("TOTAL_AMOUNT");

        console2.log("Vesting proxy:", proxy);
        console2.log("Beneficiary:", beneficiary);
        console2.log("Start:", start);
        console2.log("Cliff duration:", cliffDuration);
        console2.log("Vesting duration:", vestingDuration);
        console2.log("Total:", total);

        vm.startBroadcast(pk);
        ATWOVesting(proxy).setSchedule(beneficiary, start, cliffDuration, vestingDuration, total);
        vm.stopBroadcast();
    }
}


