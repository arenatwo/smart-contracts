// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOVoting} from "../../src/contracts/ATWOVoting.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title SetupQuestion
 * @notice Fully configures ONE voting question on-chain in a single broadcast:
 *         opens it, sets its price-per-vote, and enables its options.
 *
 *         This replaces the three hardcoded-placeholder scripts (OpenQuestion /
 *         SetPricePerVote / SetQuestionOptions). Those used ids 0/1/2 that never
 *         matched the real Firebase-derived ids the dapp votes with (and did not
 *         even agree with each other), so questions were never actually
 *         configured and vote() reverted with QuestionNotOpen — surfaced on
 *         testnet as a misleading "exceeds max transaction gas limit".
 *
 *         IDs must be encoded exactly as the dapp encodes them:
 *           - leagueId / matchId / questionId: ethers.encodeBytes32String(str),
 *             which equals `cast format-bytes32-string "<id>"`.
 *           - optionId: numeric, equals bytes32(uint256(n)).
 *
 *         Example (Base Sepolia):
 *           DEPLOYER_PRIVATE_KEY=0x... \
 *           LEAGUE_ID=$(cast format-bytes32-string "ekic45uudaod9k0480l0ersl") \
 *           MATCH_ID=$(cast format-bytes32-string "zch84ts04pwm3rulfmz21ar8") \
 *           QUESTION_ID=$(cast format-bytes32-string "Qu93A9pfd4pOfbTpw5GN") \
 *           PRICE_PER_VOTE_WEI=1000000000000000000 \
 *           forge script script/voting/SetupQuestion.s.sol \
 *             --rpc-url https://sepolia.base.org --broadcast
 *
 *         Optional env (with defaults):
 *           PRICE_PER_VOTE_WEI  uint    default 1e18 (1 ATWO)
 *           OPTION_IDS          bytes32 comma-separated list, default "1,2"
 *                               i.e. 0x..01,0x..02
 *           OPTIONS_ENABLED     bool    default true
 */
contract SetupQuestion is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");

        bytes32 leagueId = vm.envBytes32("LEAGUE_ID");
        bytes32 matchId = vm.envBytes32("MATCH_ID");
        bytes32 questionId = vm.envBytes32("QUESTION_ID");
        uint256 price = vm.envOr("PRICE_PER_VOTE_WEI", uint256(1e18));
        bool enabled = vm.envOr("OPTIONS_ENABLED", true);

        bytes32[] memory defaultOptions = new bytes32[](2);
        defaultOptions[0] = bytes32(uint256(1));
        defaultOptions[1] = bytes32(uint256(2));
        bytes32[] memory optionIds = vm.envOr("OPTION_IDS", ",", defaultOptions);

        address votingAddr = NetworkAddresses.voting();
        require(votingAddr != address(0), "voting address not set for this chain");
        ATWOVoting voting = ATWOVoting(votingAddr);

        // Fail fast with a clear message when signed by a non-admin key.
        address sender = vm.addr(deployerPrivateKey);
        require(
            voting.hasRole(voting.ADMIN_ROLE(), sender),
            "broadcaster lacks ADMIN_ROLE on voting contract"
        );

        console2.log("voting", votingAddr);
        console2.log("sender", sender);
        console2.log("leagueId");
        console2.logBytes32(leagueId);
        console2.log("matchId");
        console2.logBytes32(matchId);
        console2.log("questionId");
        console2.logBytes32(questionId);
        console2.log("pricePerVoteWei", price);
        console2.log("optionsEnabled", enabled);
        for (uint256 i = 0; i < optionIds.length; i++) {
            console2.log("optionId");
            console2.logBytes32(optionIds[i]);
        }

        vm.startBroadcast(deployerPrivateKey);
        voting.openQuestion(leagueId, matchId, questionId);
        voting.setPricePerVote(leagueId, matchId, questionId, price);
        voting.setQuestionOptions(leagueId, matchId, questionId, optionIds, enabled);
        vm.stopBroadcast();

        // Verify resulting on-chain state so a successful run is self-evident.
        console2.log("--- post-setup state ---");
        console2.log("isQuestionOpen", voting.isQuestionOpen(leagueId, matchId, questionId));
        console2.log("getPricePerVote", voting.getPricePerVote(leagueId, matchId, questionId));
        for (uint256 i = 0; i < optionIds.length; i++) {
            console2.log(
                "isOptionEnabled",
                voting.isOptionEnabled(leagueId, matchId, questionId, optionIds[i])
            );
        }
    }
}
