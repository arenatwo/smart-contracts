// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {StakingBaseTest} from "./helpers/StakingBase.t.sol";
import {IStaking} from "../../src/interfaces/IStaking.sol";

contract StakingStakeTest is StakingBaseTest {
    
    /*//////////////////////////////////////////////////////////////
                           NEGATIVE TESTS
    //////////////////////////////////////////////////////////////*/
    
    // Stake reverts if tournament window is not scheduled
    function test_Stake_Reverts_TournamentNotScheduled() public {
        // Arrange
        uint256 stakeAmount = 1000 * 10**18;
        vm.prank(owner);
        stakingContract.setMembershipNft(bytes32(uint256(1)), bytes32(uint256(6)), address(membershipNft));

        // Act + Assert
        vm.prank(user1);
        token.approve(address(stakingContract), stakeAmount);
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(IStaking.TournamentNotScheduled.selector, bytes32(uint256(6))));
        stakingContract.stake(bytes32(uint256(1)), bytes32(uint256(6)), stakeAmount);
    }

    // Stake reverts if tournament not yet active
    function test_Stake_Reverts_TournamentNotActive_BeforeStart() public {
        // Arrange
        uint256 stakeAmount = 1000 * 10**18;
        vm.warp(1_000_000);
        uint64 start = uint64(block.timestamp + 1000);
        uint64 end = uint64(start + 7 days);
        vm.prank(owner);
        stakingContract.setTournamentWindow(bytes32(uint256(9)), start, end);

        // Act + Assert
        vm.prank(user1);
        token.approve(address(stakingContract), stakeAmount);
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(IStaking.TournamentNotActive.selector, bytes32(uint256(9)), start, end, uint64(block.timestamp)));
        stakingContract.stake(bytes32(uint256(1)), bytes32(uint256(9)), stakeAmount);
    }

    // Stake reverts if tournament already finished
    function test_Stake_Reverts_TournamentNotActive_AfterEnd() public {
        // Arrange
        uint256 stakeAmount = 1000 * 10**18;
        vm.warp(2_000_000);
        uint64 end = uint64(block.timestamp - 1);
        uint64 start = uint64(end - 7 days);
        vm.prank(owner);
        stakingContract.setTournamentWindow(bytes32(uint256(11)), start, end);

        // Act + Assert
        vm.prank(user1);
        token.approve(address(stakingContract), stakeAmount);
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(IStaking.TournamentNotActive.selector, bytes32(uint256(11)), start, end, uint64(block.timestamp)));
        stakingContract.stake(bytes32(uint256(1)), bytes32(uint256(11)), stakeAmount);
    }

    // Stake reverts if membership NFT not configured
    function test_Stake_Reverts_MembershipNftNotSet() public {
        // Arrange
        uint256 stakeAmount = 1000 * 10**18;
        vm.prank(owner);
        stakingContract.setTournamentWindow(bytes32(uint256(2)), uint64(block.timestamp), uint64(block.timestamp + 7 days));

        // Act + Assert
        vm.prank(user1);
        token.approve(address(stakingContract), stakeAmount);
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(IStaking.MembershipNftNotSet.selector, bytes32(uint256(1)), bytes32(uint256(2))));
        stakingContract.stake(bytes32(uint256(1)), bytes32(uint256(2)), stakeAmount);
    }
    
    // Stake reverts if contract is paused
    function test_Stake_Reverts_WhenPaused() public {
        // Arrange
        uint256 stakeAmount = 1000 * 10**18;
        vm.prank(owner);
        stakingContract.pause();

        // Act + Assert
        vm.prank(user1);
        token.approve(address(stakingContract), stakeAmount);
        vm.prank(user1);
        vm.expectRevert();
        stakingContract.stake(bytes32(uint256(1)), bytes32(uint256(1)), stakeAmount);
    }

    // Stake reverts if caller does not have membership
    function test_Stake_Reverts_NoMembership() public {
        // Arrange
        uint256 stakeAmount = 1000 * 10**18;

        // Act + Assert
        vm.prank(user1);
        token.approve(address(stakingContract), stakeAmount);
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(IStaking.NoMembership.selector, user1, bytes32(uint256(1)), bytes32(uint256(1))));
        stakingContract.stake(bytes32(uint256(1)), bytes32(uint256(1)), stakeAmount);
    }

    /*//////////////////////////////////////////////////////////////
                           POSITIVE TESTS
    //////////////////////////////////////////////////////////////*/

    // Stake succeeds when caller holds membership, contract not paused, and within window
    function test_Stake_Succeeds() public {
        // Arrange
        uint256 stakeAmount = 1000 * 10**18;
        vm.prank(owner);
        membershipNft.mintMembership(user1);

        // Act
        vm.prank(user1);
        token.approve(address(stakingContract), stakeAmount);
        vm.prank(user1);
        stakingContract.stake(bytes32(uint256(1)), bytes32(uint256(1)), stakeAmount);

        // Assert
        assertEq(stakingContract.getUserStaked(user1, bytes32(uint256(1)), bytes32(uint256(1))), stakeAmount);
    }
}


