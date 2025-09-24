// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {VotingBaseTest} from "./helpers/VotingBase.t.sol";
import {IVoting} from "../../src/interfaces/IVoting.sol";
import {ArenaTwo} from "../../src/contracts/ArenaTwo.sol";

contract VotingVoteTest is VotingBaseTest {
    
    /*//////////////////////////////////////////////////////////////
                           NEGATIVE TESTS
    //////////////////////////////////////////////////////////////*/

    function test_Vote_Reverts_PollNotOpen() public {
        // Close poll in base setup
        vm.prank(admin);
        voting.closePoll(TOURNAMENT_ID, MATCH_ID, POLL_ID);

        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(IVoting.PollNotOpen.selector, TOURNAMENT_ID, MATCH_ID, POLL_ID));
        voting.vote(TOURNAMENT_ID, MATCH_ID, POLL_ID, bytes32(uint256(1)), 1);
    }

    function test_Vote_Reverts_PriceNotSet() public {
        // Open a new poll without price in base setup
        uint256 t = 9; uint256 m = 9; uint256 p = 9;
        vm.prank(admin);
        voting.openPoll(bytes32(t), bytes32(m), bytes32(p));
        // Do not enable any option

        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(IVoting.PricePerVoteNotSet.selector, bytes32(t), bytes32(m), bytes32(p)));
        voting.vote(bytes32(t), bytes32(m), bytes32(p), bytes32(uint256(1)), 1);
    }

    function test_Vote_Reverts_InvalidVoteCount_Zero() public {
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(IVoting.InvalidVoteCount.selector, 0));
        voting.vote(TOURNAMENT_ID, MATCH_ID, POLL_ID, bytes32(uint256(1)), 0);
    }

    /*//////////////////////////////////////////////////////////////
                           POSITIVE TESTS
    //////////////////////////////////////////////////////////////*/

    function test_Vote_Succeeds_TransfersAndEmits() public {
        uint256 userBalBefore = ArenaTwo(address(atwo)).balanceOf(user);
        uint256 treasuryBalBefore = ArenaTwo(address(atwo)).balanceOf(treasury);

        // Verify views before
        assertTrue(voting.isPollOpen(TOURNAMENT_ID, MATCH_ID, POLL_ID));
        assertEq(voting.getPricePerVote(TOURNAMENT_ID, MATCH_ID, POLL_ID), 1 ether);

        vm.startPrank(user);
        ArenaTwo(address(atwo)).approve(address(voting), type(uint256).max);
        vm.expectEmit();
        emit IVoting.VoteCast(user, TOURNAMENT_ID, MATCH_ID, POLL_ID, bytes32(uint256(1)), 3, 3 ether);
        // Option 1 is enabled in base setup
        voting.vote(TOURNAMENT_ID, MATCH_ID, POLL_ID, bytes32(uint256(1)), 3);
        vm.stopPrank();

        assertEq(ArenaTwo(address(atwo)).balanceOf(user), userBalBefore - 3 ether);
        assertEq(ArenaTwo(address(atwo)).balanceOf(treasury), treasuryBalBefore + 3 ether);

        // Verify views after (unchanged for these values)
        assertTrue(voting.isPollOpen(TOURNAMENT_ID, MATCH_ID, POLL_ID));
        assertEq(voting.getPricePerVote(TOURNAMENT_ID, MATCH_ID, POLL_ID), 1 ether);
    }

    function test_Vote_Reverts_OptionDisabled() public {
        // Disable option 1
        vm.prank(admin);
        voting.setPollOption(TOURNAMENT_ID, MATCH_ID, POLL_ID, bytes32(uint256(1)), false);

        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(IVoting.OptionNotEnabled.selector, TOURNAMENT_ID, MATCH_ID, POLL_ID, bytes32(uint256(1))));
        voting.vote(TOURNAMENT_ID, MATCH_ID, POLL_ID, bytes32(uint256(1)), 1);
    }
}
