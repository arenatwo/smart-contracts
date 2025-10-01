// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOStaking} from "../../src/contracts/ATWOStaking.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title SetLeagueWindow
 * @notice Sets the staking league window
 */
contract SetLeagueWindow is Script {
    bytes32 constant LEAGUE_ID = bytes32(uint256(1));
    uint64 constant START_TIME = 1737000000;
    uint64 constant END_TIME = 1737600000;

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        address stakingAddr = NetworkAddresses.staking();

        console2.log("Setting league window");
        console2.log("leagueId"); console2.logBytes32(LEAGUE_ID);
        console2.log("start"); console2.logUint(uint256(START_TIME));
        console2.log("end"); console2.logUint(uint256(END_TIME));

        console2.log("staking"); console2.logAddress(stakingAddr);
        ATWOStaking(stakingAddr).setLeagueWindow(LEAGUE_ID, START_TIME, END_TIME);

        vm.stopBroadcast();
    }
}


