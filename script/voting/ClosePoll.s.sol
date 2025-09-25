// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {Voting} from "../../src/contracts/Voting.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title ClosePoll
 * @notice Closes a specific poll in the Voting contract
 */
contract ClosePoll is Script {
    bytes32 constant TOURNAMENT_ID = bytes32(uint256(1));
    bytes32 constant MATCH_ID = bytes32(uint256(1));
    bytes32 constant POLL_ID = bytes32(uint256(1));

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        address votingAddr = NetworkAddresses.voting();

        console2.log("Closing poll");
        console2.log("tournamentId"); console2.logBytes32(TOURNAMENT_ID);
        console2.log("matchId"); console2.logBytes32(MATCH_ID);
        console2.log("pollId"); console2.logBytes32(POLL_ID);

        console2.log("voting"); console2.logAddress(votingAddr);
        Voting(votingAddr).closePoll(TOURNAMENT_ID, MATCH_ID, POLL_ID);

        vm.stopBroadcast();
    }
}


