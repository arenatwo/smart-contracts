// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOVoting} from "../../src/contracts/ATWOVoting.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title SetPricePerVote
 * @notice Sets price per vote for a question
 */
contract SetPricePerVote is Script {
    bytes32 constant LEAGUE_ID = bytes32(uint256(1));
    bytes32 constant MATCH_ID = bytes32(uint256(1));
    bytes32 constant QUESTION_ID = bytes32(uint256(1));
    uint256 constant PRICE_PER_VOTE_WEI = 1e18;

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        address votingAddr = NetworkAddresses.voting();

        console2.log("Setting price per vote");
        console2.log("leagueId"); console2.logBytes32(LEAGUE_ID);
        console2.log("matchId"); console2.logBytes32(MATCH_ID);
        console2.log("questionId"); console2.logBytes32(QUESTION_ID);
        console2.log("price"); console2.logUint(PRICE_PER_VOTE_WEI);

        console2.log("voting"); console2.logAddress(votingAddr);
        ATWOVoting(votingAddr).setPricePerVote(LEAGUE_ID, MATCH_ID, QUESTION_ID, PRICE_PER_VOTE_WEI);

        vm.stopBroadcast();
    }
}


