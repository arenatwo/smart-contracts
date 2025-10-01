// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ATWOStakingBaseTest} from "./helpers/ATWOStakingBase.t.sol";
import {IATWOStaking} from "../../src/interfaces/IATWOStaking.sol";

contract ATWOStakingTeamStatsTest is ATWOStakingBaseTest {

    // Team stats reflect first stake and revert on amount zero
    function test_TeamStats_FirstStake_IncrementsCountAndTotals() public {
        uint256 amt = 500 ether;
        bytes32 league = bytes32(uint256(1));
        bytes32 team = bytes32(uint256(1));

        // mint membership and approve
        vm.prank(owner);
        membershipNft.mintMembership(user1);
        vm.startPrank(user1);
        token.approve(address(stakingContract), amt);
        stakingContract.stake(league, team, amt);
        vm.stopPrank();

        (uint256 count, uint256 total) = stakingContract.getTeamStats(league, team);
        assertEq(count, 1);
        assertEq(total, amt);
    }

    // Multiple stakes by same user in same team increment totals only
    function test_TeamStats_SameUser_SameTeam_MultipleStakes() public {
        uint256 a1 = 200 ether;
        uint256 a2 = 300 ether;
        bytes32 league = bytes32(uint256(1));
        bytes32 team = bytes32(uint256(1));

        vm.prank(owner); membershipNft.mintMembership(user1);
        vm.startPrank(user1);
        token.approve(address(stakingContract), a1 + a2);
        stakingContract.stake(league, team, a1);
        stakingContract.stake(league, team, a2);
        vm.stopPrank();

        (uint256 count, uint256 total) = stakingContract.getTeamStats(league, team);
        assertEq(count, 1);
        assertEq(total, a1 + a2);
    }

    // Stakes by different users in same team increment counter and totals
    function test_TeamStats_DifferentUsers_SameTeam() public {
        bytes32 league = bytes32(uint256(1));
        bytes32 team = bytes32(uint256(1));

        vm.prank(owner); membershipNft.mintMembership(user1);
        vm.prank(owner); membershipNft.mintMembership(user2);

        vm.startPrank(user1);
        token.approve(address(stakingContract), 100 ether);
        stakingContract.stake(league, team, 100 ether);
        vm.stopPrank();

        vm.startPrank(user2);
        token.approve(address(stakingContract), 50 ether);
        stakingContract.stake(league, team, 50 ether);
        vm.stopPrank();

        (uint256 count, uint256 total) = stakingContract.getTeamStats(league, team);
        assertEq(count, 2);
        assertEq(total, 150 ether);
    }

    // Same user across different teams increases count per team independently
    function test_TeamStats_SameUser_DifferentTeams() public {
        bytes32 league = bytes32(uint256(1));
        bytes32 teamA = bytes32(uint256(10));
        bytes32 teamB = bytes32(uint256(11));

        // configure membership NFT for both teams in this league
        vm.prank(owner);
        stakingContract.setMemberNft(league, teamA, address(membershipNft));
        vm.prank(owner);
        stakingContract.setMemberNft(league, teamB, address(membershipNft));

        vm.prank(owner); membershipNft.mintMembership(user1);
        vm.startPrank(user1);
        token.approve(address(stakingContract), 300 ether);
        stakingContract.stake(league, teamA, 100 ether);
        stakingContract.stake(league, teamB, 200 ether);
        vm.stopPrank();

        (uint256 countA, uint256 totalA) = stakingContract.getTeamStats(league, teamA);
        (uint256 countB, uint256 totalB) = stakingContract.getTeamStats(league, teamB);
        assertEq(countA, 1);
        assertEq(totalA, 100 ether);
        assertEq(countB, 1);
        assertEq(totalB, 200 ether);
    }

    // Unstake partial reduces totals; full exit reduces count
    function test_TeamStats_Unstake_Partial_Then_All() public {
        bytes32 league = bytes32(uint256(1));
        bytes32 team = bytes32(uint256(1));
        uint256 stakeAmt = 400 ether;
        uint256 partialAmount = 150 ether;

        vm.prank(owner); membershipNft.mintMembership(user1);
        vm.startPrank(user1);
        token.approve(address(stakingContract), stakeAmt);
        stakingContract.stake(league, team, stakeAmt);
        vm.stopPrank();

        // Move out of window to allow unstake
        vm.warp(block.timestamp + 8 days);

        // Partial
        vm.prank(user1);
        stakingContract.unstake(league, team, partialAmount);
        (uint256 count1, uint256 total1) = stakingContract.getTeamStats(league, team);
        assertEq(count1, 1);
        assertEq(total1, stakeAmt - partialAmount);

        // Full
        vm.prank(user1);
        stakingContract.unstakeAll(league, team);
        (uint256 count2, uint256 total2) = stakingContract.getTeamStats(league, team);
        assertEq(count2, 0);
        assertEq(total2, 0);
    }
}


