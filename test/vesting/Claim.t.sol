// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ATWOVestingBaseTest} from "./helpers/ATWOVestingBase.t.sol";
import {IATWOVesting} from "../../src/interfaces/IATWOVesting.sol";

contract ATWOVestingClaimTest is ATWOVestingBaseTest {

    function test_Claim_Reverts_NothingBeforeCliff() public {
        uint64 start = uint64(block.timestamp + 100);
        uint64 cliffDuration = 100; // 100 seconds cliff
        uint64 vestingDuration = 1_000;
        uint256 total = 1_000e18;

        vm.startPrank(admin);
        // fund vesting contract directly
        atwo.transfer(address(vesting), total);
        // set schedule
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, total);
        vm.stopPrank();

        // before cliff
        vm.warp(start + 50); // < start + cliffDuration
        uint256 claimable = vesting.getClaimableAmount(user);
        assertEq(claimable, 0);
        vm.prank(user);
        vm.expectRevert(IATWOVesting.NothingToClaim.selector);
        vesting.claim();
    }

    function test_Claim_LinearlyAfterCliff() public {
        uint64 start = uint64(block.timestamp + 100);
        uint64 cliffDuration = 10; // cliff shortly after start
        uint64 vestingDuration = 1_000;
        uint256 total = 10_000e18;

        vm.startPrank(admin);
        atwo.transfer(address(vesting), total);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, total);
        vm.stopPrank();

        // warp to midway through vesting (after cliff)
        vm.warp(start + cliffDuration + vestingDuration / 2);
        uint256 expectedVested = (total * (vestingDuration / 2)) / vestingDuration; // 50%

        uint256 claimableBefore = vesting.getClaimableAmount(user);
        assertEq(claimableBefore, expectedVested);

        uint256 before = atwo.balanceOf(user);
        vm.prank(user);
        vesting.claim();
        uint256 afterBal = atwo.balanceOf(user);
        assertEq(afterBal - before, expectedVested);

        // After claiming once, claimable should be 0 at same timestamp
        assertEq(vesting.getClaimableAmount(user), 0);
    }

    function test_Claim_AllAfterEnd() public {
        uint64 start = uint64(block.timestamp + 100);
        uint64 cliffDuration = 0; // cliff at start
        uint64 vestingDuration = 1_000;
        uint256 total = 5_000e18;

        vm.startPrank(admin);
        atwo.transfer(address(vesting), total);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, total);
        vm.stopPrank();

        // warp to after end
        vm.warp(start + cliffDuration + vestingDuration + 1);

        uint256 before = atwo.balanceOf(user);
        vm.prank(user);
        vesting.claim();
        uint256 afterBal = atwo.balanceOf(user);
        assertEq(afterBal - before, total);

        // no more claimable
        assertEq(vesting.getClaimableAmount(user), 0);
    }

    function test_Claim_Reverts_WhenPaused() public {
        uint64 start = uint64(block.timestamp + 10);
        uint64 cliffDuration = 0; 
        uint64 vestingDuration = 100;
        uint256 total = 1_000e18;

        vm.startPrank(admin);
        atwo.transfer(address(vesting), total);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, total);
        vesting.pause();
        vm.stopPrank();

        vm.warp(start + 50);
        vm.prank(user);
        vm.expectRevert(bytes4(keccak256("EnforcedPause()")));
        vesting.claim();
    }
}



