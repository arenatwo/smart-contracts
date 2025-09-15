// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {VotingBaseTest} from "./helpers/VotingBase.t.sol";
import {IVoting} from "../../src/interfaces/IVoting.sol";
import {ArenaTwo} from "../../src/contracts/ArenaTwo.sol";

contract VotingVoteTest is VotingBaseTest {
    
    /*//////////////////////////////////////////////////////////////
                           NEGATIVE TESTS
    //////////////////////////////////////////////////////////////*/
    function testVote_Reverts_PollNotOpen() public {
        // close poll
        vm.prank(admin);
        voting.closePoll(TOURNAMENT_ID, MATCH_ID, POLL_ID);

        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(IVoting.PollNotOpen.selector, TOURNAMENT_ID, MATCH_ID, POLL_ID));
        voting.vote(TOURNAMENT_ID, MATCH_ID, POLL_ID, 1, 1);
    }

    function testVote_Reverts_PriceNotSet() public {
        // open a new poll without price
        uint256 t = 9; uint256 m = 9; uint256 p = 9;
        vm.prank(admin);
        voting.openPoll(t, m, p);

        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(IVoting.PricePerVoteNotSet.selector, t, m, p));
        voting.vote(t, m, p, 1, 1);
    }

    function testVote_Reverts_InvalidVoteCount_Zero() public {
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(IVoting.InvalidVoteCount.selector, 0));
        voting.vote(TOURNAMENT_ID, MATCH_ID, POLL_ID, 1, 0);
    }

    // ----------------------------------------------------------------
    // Positive tests
    // ----------------------------------------------------------------

    function testVote_Succeeds_TransfersAndEmits() public {
        uint256 userBalBefore = ArenaTwo(address(atwo)).balanceOf(user);
        uint256 treasuryBalBefore = ArenaTwo(address(atwo)).balanceOf(treasury);

        // verify views before
        assertTrue(voting.isPollOpen(TOURNAMENT_ID, MATCH_ID, POLL_ID));
        assertEq(voting.getPricePerVote(TOURNAMENT_ID, MATCH_ID, POLL_ID), 1 ether);

        vm.startPrank(user);
        ArenaTwo(address(atwo)).approve(address(voting), type(uint256).max);
        vm.expectEmit();
        emit IVoting.VoteCast(user, TOURNAMENT_ID, MATCH_ID, POLL_ID, 2, 3, 3 ether);
        voting.vote(TOURNAMENT_ID, MATCH_ID, POLL_ID, 2, 3);
        vm.stopPrank();

        assertEq(ArenaTwo(address(atwo)).balanceOf(user), userBalBefore - 3 ether);
        assertEq(ArenaTwo(address(atwo)).balanceOf(treasury), treasuryBalBefore + 3 ether);

        // verify views after (unchanged for these values)
        assertTrue(voting.isPollOpen(TOURNAMENT_ID, MATCH_ID, POLL_ID));
        assertEq(voting.getPricePerVote(TOURNAMENT_ID, MATCH_ID, POLL_ID), 1 ether);
    }
}
