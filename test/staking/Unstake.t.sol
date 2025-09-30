// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ATWOStakingBaseTest} from "./helpers/ATWOStakingBase.t.sol";
import {IATWOStaking} from "../../src/interfaces/IATWOStaking.sol";

contract ATWOStakingUnstakeTest is ATWOStakingBaseTest {
    
    /*//////////////////////////////////////////////////////////////
                           NEGATIVE TESTS
    //////////////////////////////////////////////////////////////*/
    
    // Unstake reverts when user has no stake
    function test_Unstake_Reverts_NoStake() public {
        // Arrange
        vm.warp(block.timestamp + 8 days);

        // Act + Assert
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(IATWOStaking.NoStake.selector, user1, bytes32(uint256(1)), bytes32(uint256(1))));
        stakingContract.unstake(bytes32(uint256(1)), bytes32(uint256(1)), 1);
    }

    // Unstake reverts when requesting more than staked
    function test_Unstake_Reverts_Insufficient() public {
        // Arrange
        uint256 stakeAmount = 500 * 10**18;
        uint256 request = 700 * 10**18;
        vm.prank(owner);
        membershipNft.mintMembership(user1);
        vm.prank(user1);
        token.approve(address(stakingContract), stakeAmount);
        vm.prank(user1);
        stakingContract.stake(bytes32(uint256(1)), bytes32(uint256(1)), stakeAmount);
        // Revert while in progress
        vm.warp(block.timestamp + 1);
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(
            IATWOStaking.LeagueInProgress.selector,
            bytes32(uint256(1)),
            uint64(block.timestamp - 1),
            uint64(block.timestamp + 7 days - 1),
            uint64(block.timestamp)
        ));
        stakingContract.unstake(bytes32(uint256(1)), bytes32(uint256(1)), request);

        // Move past window and test insufficient
        vm.warp(block.timestamp + 8 days);

        // Act + Assert
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(IATWOStaking.InsufficientStaked.selector, user1, request, stakeAmount));
        stakingContract.unstake(bytes32(uint256(1)), bytes32(uint256(1)), request);
    }

    /*//////////////////////////////////////////////////////////////
                           POSITIVE TESTS
    //////////////////////////////////////////////////////////////*/

    // Unstake all after tournament window closes
    function test_UnstakeAll_Succeeds() public {
        // Arrange
        uint256 stakeAmount = 1000 * 10**18;
        vm.prank(owner);
        membershipNft.mintMembership(user1);
        vm.prank(user1);
        token.approve(address(stakingContract), stakeAmount);
        vm.prank(user1);
        stakingContract.stake(bytes32(uint256(1)), bytes32(uint256(1)), stakeAmount);
        vm.warp(block.timestamp + 8 days);

        // Act
        vm.prank(user1);
        stakingContract.unstakeAll(bytes32(uint256(1)), bytes32(uint256(1)));

        // Assert
        assertEq(stakingContract.getUserStaked(user1, bytes32(uint256(1)), bytes32(uint256(1))), 0);
    }

    // Unstake partial amount returns only requested tokens and updates balance
    function test_Unstake_Partial_Succeeds() public {
        // Arrange
        uint256 stakeAmount = 1000 * 10**18;
        uint256 partialAmount = 400 * 10**18;
        vm.prank(owner);
        membershipNft.mintMembership(user1);
        vm.prank(user1);
        token.approve(address(stakingContract), stakeAmount);
        vm.prank(user1);
        stakingContract.stake(bytes32(uint256(1)), bytes32(uint256(1)), stakeAmount);
        vm.warp(block.timestamp + 8 days);

        // Act
        vm.prank(user1);
        stakingContract.unstake(bytes32(uint256(1)), bytes32(uint256(1)), partialAmount);

        // Assert
        assertEq(stakingContract.getUserStaked(user1, bytes32(uint256(1)), bytes32(uint256(1))), stakeAmount - partialAmount);
    }
}


