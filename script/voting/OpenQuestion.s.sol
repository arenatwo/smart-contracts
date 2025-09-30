// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOVoting} from "../../src/contracts/ATWOVoting.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title OpenQuestion
 * @notice Opens a specific question in the Voting contract
 */
contract OpenQuestion is Script {
    bytes32 constant LEAGUE_ID = bytes32(uint256(1));
    bytes32 constant MATCH_ID = bytes32(uint256(1));
    bytes32 constant QUESTION_ID = bytes32(uint256(1));

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        address votingAddr = NetworkAddresses.voting();

        console2.log("Opening question");
        console2.log("leagueId"); console2.logBytes32(LEAGUE_ID);
        console2.log("matchId"); console2.logBytes32(MATCH_ID);
        console2.log("questionId"); console2.logBytes32(QUESTION_ID);

        console2.log("voting"); console2.logAddress(votingAddr);
        ATWOVoting(votingAddr).openQuestion(LEAGUE_ID, MATCH_ID, QUESTION_ID);

        vm.stopBroadcast();
    }
}


