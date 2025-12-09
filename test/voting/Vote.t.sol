// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {ATWOVotingBaseTest} from "./helpers/ATWOVotingBase.t.sol";
import {IATWOVoting} from "../../src/interfaces/IATWOVoting.sol";
import {ATWO} from "../../src/contracts/ATWO.sol";
import {ATWOVoting} from "../../src/contracts/ATWOVoting.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract ATWOVotingVoteTest is ATWOVotingBaseTest {
    
    /*//////////////////////////////////////////////////////////////
                           NEGATIVE TESTS
    //////////////////////////////////////////////////////////////*/

    // Vote reverts when treasury is not set
    function test_Vote_Reverts_TreasuryNotSet() public {
        // Create a fresh voting contract without treasury
        ATWOVoting impl = new ATWOVoting();
        bytes memory initData = abi.encodeCall(ATWOVoting.initialize, (address(atwo), admin));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        ATWOVoting freshVoting = ATWOVoting(address(proxy));
        
        // Configure voting question but don't set treasury
        vm.startPrank(admin);
        freshVoting.openQuestion(LEAGUE_ID, MATCH_ID, QUESTION_ID);
        freshVoting.setPricePerVote(LEAGUE_ID, MATCH_ID, QUESTION_ID, 1 ether);
        freshVoting.setQuestionOption(LEAGUE_ID, MATCH_ID, QUESTION_ID, bytes32(uint256(1)), true);
        vm.stopPrank();
        
        // Try to vote without treasury set
        vm.startPrank(user);
        ATWO(address(atwo)).approve(address(freshVoting), type(uint256).max);
        vm.expectRevert(IATWOVoting.TreasuryNotSet.selector);
        freshVoting.vote(LEAGUE_ID, MATCH_ID, QUESTION_ID, bytes32(uint256(1)), 1);
        vm.stopPrank();
    }

    // Vote reverts when question not open
    function test_Vote_Reverts_QuestionNotOpen() public {
        // Close question in base setup
        vm.prank(admin);
        voting.closeQuestion(LEAGUE_ID, MATCH_ID, QUESTION_ID);

        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(IATWOVoting.QuestionNotOpen.selector, LEAGUE_ID, MATCH_ID, QUESTION_ID));
        voting.vote(LEAGUE_ID, MATCH_ID, QUESTION_ID, bytes32(uint256(1)), 1);
    }

    // Vote reverts when price per vote not set
    function test_Vote_Reverts_PriceNotSet() public {
        // Open a new question without price in base setup
        uint256 t = 9; uint256 m = 9; uint256 p = 9;
        vm.prank(admin);
        voting.openQuestion(bytes32(t), bytes32(m), bytes32(p));
        // Do not enable any option

        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(IATWOVoting.PricePerVoteNotSet.selector, bytes32(t), bytes32(m), bytes32(p)));
        voting.vote(bytes32(t), bytes32(m), bytes32(p), bytes32(uint256(1)), 1);
    }

    // Vote reverts when votes is zero
    function test_Vote_Reverts_InvalidVoteCount_Zero() public {
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(IATWOVoting.InvalidVoteCount.selector, 0));
        voting.vote(LEAGUE_ID, MATCH_ID, QUESTION_ID, bytes32(uint256(1)), 0);
    }

    /*//////////////////////////////////////////////////////////////
                           POSITIVE TESTS
    //////////////////////////////////////////////////////////////*/

    // Vote succeeds, transfers and emits
    function test_Vote_Succeeds_TransfersAndEmits() public {
        uint256 userBalBefore = ATWO(address(atwo)).balanceOf(user);
        uint256 treasuryBalBefore = ATWO(address(atwo)).balanceOf(treasury);

        // Verify views before
        assertTrue(voting.isQuestionOpen(LEAGUE_ID, MATCH_ID, QUESTION_ID));
        assertEq(voting.getPricePerVote(LEAGUE_ID, MATCH_ID, QUESTION_ID), 1 ether);

        vm.startPrank(user);
        ATWO(address(atwo)).approve(address(voting), type(uint256).max);
        vm.expectEmit();
        emit IATWOVoting.VoteCast(user, LEAGUE_ID, MATCH_ID, QUESTION_ID, bytes32(uint256(1)), 3, 3 ether);
        // Option 1 is enabled in base setup
        voting.vote(LEAGUE_ID, MATCH_ID, QUESTION_ID, bytes32(uint256(1)), 3);
        vm.stopPrank();

        assertEq(ATWO(address(atwo)).balanceOf(user), userBalBefore - 3 ether);
        assertEq(ATWO(address(atwo)).balanceOf(treasury), treasuryBalBefore + 3 ether);

        // Verify views after (unchanged for these values)
        assertTrue(voting.isQuestionOpen(LEAGUE_ID, MATCH_ID, QUESTION_ID));
        assertEq(voting.getPricePerVote(LEAGUE_ID, MATCH_ID, QUESTION_ID), 1 ether);
    }

    // Vote reverts when option disabled
    function test_Vote_Reverts_OptionDisabled() public {
        // Disable option 1
        vm.prank(admin);
        voting.setQuestionOption(LEAGUE_ID, MATCH_ID, QUESTION_ID, bytes32(uint256(1)), false);

        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(IATWOVoting.OptionNotEnabled.selector, LEAGUE_ID, MATCH_ID, QUESTION_ID, bytes32(uint256(1))));
        voting.vote(LEAGUE_ID, MATCH_ID, QUESTION_ID, bytes32(uint256(1)), 1);
    }
}
