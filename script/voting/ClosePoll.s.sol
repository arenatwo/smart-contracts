// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {Voting} from "../../src/contracts/Voting.sol";

/**
 * @title ClosePoll
 * @notice Closes a specific poll in the Voting contract
 */
contract ClosePoll is Script {
    uint256 constant TOURNAMENT_ID = 1;
    uint256 constant MATCH_ID = 1;
    uint256 constant POLL_ID = 1;

    function run(address votingAddr) external {
        uint256 pk = vm.envUint("DEPLOYER_PRIVATE_KEY");
        vm.startBroadcast(pk);

        console2.log("Closing poll");
        console2.log("tournamentId"); console2.logUint(TOURNAMENT_ID);
        console2.log("matchId"); console2.logUint(MATCH_ID);
        console2.log("pollId"); console2.logUint(POLL_ID);
        console2.log("voting"); console2.logAddress(votingAddr);
        Voting(votingAddr).closePoll(TOURNAMENT_ID, MATCH_ID, POLL_ID);

        vm.stopBroadcast();
    }
}


