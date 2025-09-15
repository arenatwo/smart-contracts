// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {Voting} from "../../src/contracts/Voting.sol";

/**
 * @title ConfigureVoting
 * @notice Basic operations to set treasury, price per vote, and open/close polls
 */
contract ConfigureVoting is Script {
    address public constant VOTING_ADDRESS = 0x0000000000000000000000000000000000000000; // TODO set

    // Flags
    bool public constant DO_SET_TREASURY = false;
    bool public constant DO_SET_PRICE    = false;
    bool public constant DO_OPEN_POLL    = false;
    bool public constant DO_CLOSE_POLL   = false;

    // Params
    address public constant NEW_TREASURY = 0x0000000000000000000000000000000000000000; // TODO set
    uint256 public constant TOURNAMENT_ID = 1;
    uint256 public constant MATCH_ID = 1;
    uint256 public constant POLL_ID = 1;
    uint256 public constant NEW_PRICE_PER_VOTE = 1 ether; // example

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(pk);

        Voting voting = Voting(VOTING_ADDRESS);
        console2.log("Configuring voting:", VOTING_ADDRESS);

        if (DO_SET_TREASURY) {
            console2.log("Setting treasury:", NEW_TREASURY);
            voting.setTreasury(NEW_TREASURY);
        }
        if (DO_SET_PRICE) {
            console2.log("Setting price per vote:", NEW_PRICE_PER_VOTE);
            voting.setPricePerVote(TOURNAMENT_ID, MATCH_ID, POLL_ID, NEW_PRICE_PER_VOTE);
        }
        if (DO_OPEN_POLL) {
            console2.log("Opening poll:", TOURNAMENT_ID, MATCH_ID, POLL_ID);
            voting.openPoll(TOURNAMENT_ID, MATCH_ID, POLL_ID);
        }
        if (DO_CLOSE_POLL) {
            console2.log("Closing poll:", TOURNAMENT_ID, MATCH_ID, POLL_ID);
            voting.closePoll(TOURNAMENT_ID, MATCH_ID, POLL_ID);
        }

        vm.stopBroadcast();
    }
}
