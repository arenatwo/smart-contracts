// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {Voting} from "../../src/contracts/Voting.sol";

/**
 * @title SetPollOptions
 * @notice Enables/disables a list of options for a poll
 */
contract SetPollOptions is Script {
    uint256 constant TOURNAMENT_ID = 0;
    uint256 constant MATCH_ID = 0;
    uint256 constant POLL_ID = 1;
    uint256[] optionIds;
    bool constant ENABLED = true;

    function run(address votingAddr) external {
        uint256 pk = vm.envUint("DEPLOYER_PRIVATE_KEY");
        vm.startBroadcast(pk);

        console2.log("Setting poll options");
        console2.log("tournamentId"); console2.logUint(TOURNAMENT_ID);
        console2.log("matchId"); console2.logUint(MATCH_ID);
        console2.log("pollId"); console2.logUint(POLL_ID);
        console2.log("enabled"); console2.logBool(ENABLED);
        console2.log("voting"); console2.logAddress(votingAddr);
        uint256[] memory localOptionIds = new uint256[](3);
        localOptionIds[0] = 0;
        localOptionIds[1] = 1;
        localOptionIds[2] = 2;
        Voting(votingAddr).setPollOptions(TOURNAMENT_ID, MATCH_ID, POLL_ID, localOptionIds, ENABLED);

        vm.stopBroadcast();
    }
}


