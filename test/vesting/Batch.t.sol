// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {ATWOVestingBaseTest} from "./helpers/ATWOVestingBase.t.sol";
import {ATWOVesting} from "../../src/contracts/ATWOVesting.sol";
import {IATWOVesting} from "../../src/interfaces/IATWOVesting.sol";

contract ATWOVestingBatchTest is ATWOVestingBaseTest {
    function test_SetScheduleBatch_Reverts_LengthMismatch() public {
        address[] memory users = new address[](2);
        users[0] = user;
        users[1] = makeAddr("u2");

        uint64[] memory startTimes = new uint64[](1);
        startTimes[0] = uint64(block.timestamp + 10);

        uint64[] memory cliffDurations = new uint64[](2);
        cliffDurations[0] = 0;
        cliffDurations[1] = 0;

        uint64[] memory vestingDurations = new uint64[](2);
        vestingDurations[0] = 100;
        vestingDurations[1] = 100;

        uint256[] memory totals = new uint256[](2);
        totals[0] = 1e18;
        totals[1] = 2e18;

        vm.prank(admin);
        vm.expectRevert(IATWOVesting.LengthMismatch.selector);
        vesting.setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);
    }

    function test_SetScheduleBatch_Reverts_UserZeroAddress() public {
        address[] memory users = new address[](1);
        users[0] = address(0);

        uint64[] memory startTimes = new uint64[](1);
        startTimes[0] = uint64(block.timestamp + 1);

        uint64[] memory cliffDurations = new uint64[](1);
        cliffDurations[0] = 0;

        uint64[] memory vestingDurations = new uint64[](1);
        vestingDurations[0] = 100;

        uint256[] memory totals = new uint256[](1);
        totals[0] = 1e18;

        vm.prank(admin);
        vm.expectRevert(IATWOVesting.ZeroAddress.selector);
        vesting.setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);
    }

    function test_SetScheduleBatch_Reverts_InvalidParams() public {
        address[] memory users = new address[](1);
        users[0] = user;

        uint64[] memory startTimes = new uint64[](1);
        startTimes[0] = 0; // invalid

        uint64[] memory cliffDurations = new uint64[](1);
        cliffDurations[0] = 0;

        uint64[] memory vestingDurations = new uint64[](1);
        vestingDurations[0] = 0; // invalid

        uint256[] memory totals = new uint256[](1);
        totals[0] = 1e18;

        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOVesting.InvalidSchedule.selector, uint64(0), uint64(0), uint64(0)));
        vesting.setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);
    }

    function test_SetScheduleBatch_Succeeds_EmitsAndPersists() public {
        address u1 = user;
        address u2 = makeAddr("u2");

        address[] memory users = new address[](2);
        users[0] = u1;
        users[1] = u2;

        uint64 start = uint64(block.timestamp + 100);
        uint64[] memory startTimes = new uint64[](2);
        startTimes[0] = start;
        startTimes[1] = start;

        uint64[] memory cliffDurations = new uint64[](2);
        cliffDurations[0] = 10;
        cliffDurations[1] = 20;

        uint64[] memory vestingDurations = new uint64[](2);
        vestingDurations[0] = 1000;
        vestingDurations[1] = 2000;

        uint256[] memory totals = new uint256[](2);
        totals[0] = 1_000e18;
        totals[1] = 2_000e18;

        // Fund contract with sufficient balance
        uint256 totalObligations = totals[0] + totals[1];
        vm.startPrank(admin);
        atwo.transfer(address(vesting), totalObligations);
        vm.expectEmit(true, false, false, true, address(vesting));
        emit IATWOVesting.ScheduleUpdated(u1, startTimes[0], cliffDurations[0], vestingDurations[0], totals[0]);
        vm.expectEmit(true, false, false, true, address(vesting));
        emit IATWOVesting.ScheduleUpdated(u2, startTimes[1], cliffDurations[1], vestingDurations[1], totals[1]);
        vesting.setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);
        vm.stopPrank();

        (uint64 s, uint64 c, uint64 v, uint256 t, uint256 cl) = vesting.scheduleByUser(u1);
        assertEq(s, startTimes[0]);
        assertEq(c, cliffDurations[0]);
        assertEq(v, vestingDurations[0]);
        assertEq(t, totals[0]);
        assertEq(cl, 0);
        (s, c, v, t, cl) = vesting.scheduleByUser(u2);
        assertEq(s, startTimes[1]);
        assertEq(c, cliffDurations[1]);
        assertEq(v, vestingDurations[1]);
        assertEq(t, totals[1]);
        assertEq(cl, 0);
    }

    function test_SetScheduleBatch_PreservesClaimed_And_RevertsIfBelowClaimed() public {
        // Initial schedule and claim some
        uint64 start = uint64(block.timestamp + 1);
        uint64 cliff = 0;
        uint64 duration = 100;
        uint256 total = 1_000e18;

        vm.startPrank(admin);
        atwo.transfer(address(vesting), total);
        vesting.setSchedule(user, start, cliff, duration, total);
        vm.stopPrank();

        // Warp into vesting period and claim
        vm.warp(start + 50);
        uint256 claimableMid = vesting.getClaimableAmount(user);
        vm.prank(user);
        vesting.claim();

        // Update via batch with a larger total; should preserve claimed
        address[] memory users = new address[](1);
        users[0] = user;
        uint64[] memory startTimes = new uint64[](1);
        startTimes[0] = start;
        uint64[] memory cliffDurations = new uint64[](1);
        cliffDurations[0] = cliff;
        uint64[] memory vestingDurations = new uint64[](1);
        vestingDurations[0] = duration;
        uint256[] memory totals = new uint256[](1);
        totals[0] = total + 1; // enlarge

        // Add additional balance to cover increased obligations
        vm.startPrank(admin);
        uint256 currentBalance = atwo.balanceOf(address(vesting));
        if (totals[0] > currentBalance) {
            atwo.transfer(address(vesting), totals[0] - currentBalance);
        }
        vesting.setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);
        vm.stopPrank();

        (, , , , uint256 claimedAfter) = vesting.scheduleByUser(user);
        assertEq(claimedAfter, claimableMid);

        // Now try shrinking below claimed: should revert
        totals[0] = claimableMid - 1;
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOVesting.InvalidSchedule.selector, start, cliff, duration));
        vesting.setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);
    }

    function test_SetScheduleBatch_Reverts_WhenTotalBelowVested_NotClaimed() public {
        uint64 start = uint64(block.timestamp + 1);
        uint64 cliff = 0;
        uint64 duration = 1_000;
        uint256 total = 10_000e18;

        // Fund contract and set schedule
        vm.startPrank(admin);
        atwo.transfer(address(vesting), total);
        vesting.setSchedule(user, start, cliff, duration, total);
        vm.stopPrank();

        // Warp to middle of vesting period (50% vested)
        vm.warp(start + (duration / 2));
        uint256 vestedAmount = vesting.getUnlockedAmount(user, uint64(block.timestamp));
        assertEq(vestedAmount, total / 2);

        // User hasn't claimed yet
        (, , , , uint256 claimedBefore) = vesting.scheduleByUser(user);
        assertEq(claimedBefore, 0);

        // Attempt to shrink total below vested amount via batch (should revert)
        address[] memory users = new address[](1);
        users[0] = user;
        uint64[] memory startTimes = new uint64[](1);
        startTimes[0] = start;
        uint64[] memory cliffDurations = new uint64[](1);
        cliffDurations[0] = cliff;
        uint64[] memory vestingDurations = new uint64[](1);
        vestingDurations[0] = duration;
        uint256[] memory totals = new uint256[](1);
        totals[0] = vestedAmount - 1; // Below vested

        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOVesting.InvalidSchedule.selector, start, cliff, duration));
        vesting.setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);
    }

    function test_SetScheduleBatch_Succeeds_WhenTotalEqualsVested() public {
        uint64 start = uint64(block.timestamp + 1);
        uint64 cliff = 0;
        uint64 duration = 1_000;
        uint256 total = 10_000e18;

        // Fund contract and set schedule
        vm.startPrank(admin);
        atwo.transfer(address(vesting), total);
        vesting.setSchedule(user, start, cliff, duration, total);
        vm.stopPrank();

        // Warp to middle of vesting period (50% vested)
        vm.warp(start + (duration / 2));
        uint256 vestedAmount = vesting.getUnlockedAmount(user, uint64(block.timestamp));
        assertEq(vestedAmount, total / 2);

        // Setting total equal to vested amount via batch should succeed
        address[] memory users = new address[](1);
        users[0] = user;
        uint64[] memory startTimes = new uint64[](1);
        startTimes[0] = start;
        uint64[] memory cliffDurations = new uint64[](1);
        cliffDurations[0] = cliff;
        uint64[] memory vestingDurations = new uint64[](1);
        vestingDurations[0] = duration;
        uint256[] memory totals = new uint256[](1);
        totals[0] = vestedAmount;

        vm.prank(admin);
        vesting.setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);

        (, , , uint256 sTotal, uint256 sClaimed) = vesting.scheduleByUser(user);
        assertEq(sTotal, vestedAmount);
        assertEq(sClaimed, 0); // Claimed should be preserved
    }

    function test_SetScheduleBatch_Succeeds_WhenTotalAboveVested() public {
        uint64 start = uint64(block.timestamp + 1);
        uint64 cliff = 0;
        uint64 duration = 1_000;
        uint256 total = 10_000e18;

        // Fund contract and set schedule
        vm.startPrank(admin);
        atwo.transfer(address(vesting), total);
        vesting.setSchedule(user, start, cliff, duration, total);
        vm.stopPrank();

        // Warp to middle of vesting period (50% vested)
        vm.warp(start + (duration / 2));
        uint256 vestedAmount = vesting.getUnlockedAmount(user, uint64(block.timestamp));
        assertEq(vestedAmount, total / 2);

        // Setting total above vested amount via batch should succeed
        address[] memory users = new address[](1);
        users[0] = user;
        uint64[] memory startTimes = new uint64[](1);
        startTimes[0] = start;
        uint64[] memory cliffDurations = new uint64[](1);
        cliffDurations[0] = cliff;
        uint64[] memory vestingDurations = new uint64[](1);
        vestingDurations[0] = duration;
        uint256[] memory totals = new uint256[](1);
        totals[0] = vestedAmount + 1_000e18; // Above vested

        vm.prank(admin);
        vesting.setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);

        (, , , uint256 sTotal, uint256 sClaimed) = vesting.scheduleByUser(user);
        assertEq(sTotal, vestedAmount + 1_000e18);
        assertEq(sClaimed, 0); // Claimed should be preserved
    }

    function test_SetScheduleBatch_Reverts_WhenTotalBelowVested_WithPartialClaim() public {
        uint64 start = uint64(block.timestamp + 1);
        uint64 cliff = 0;
        uint64 duration = 1_000;
        uint256 total = 10_000e18;

        // Fund contract and set schedule
        vm.startPrank(admin);
        atwo.transfer(address(vesting), total);
        vesting.setSchedule(user, start, cliff, duration, total);
        vm.stopPrank();

        // Warp to 25% of vesting period (25% vested = 2_500e18)
        vm.warp(start + (duration / 4));
        uint256 vestedAmount = vesting.getUnlockedAmount(user, uint64(block.timestamp));
        assertEq(vestedAmount, total / 4); // 2_500e18

        // User claims all available (2_500e18)
        vm.prank(user);
        vesting.claim();

        (, , , , uint256 claimedAfter) = vesting.scheduleByUser(user);
        assertEq(claimedAfter, vestedAmount); // User claimed all vested amount
        
        // Warp forward to 50% of vesting period (50% vested = 5_000e18)
        vm.warp(start + (duration / 2));
        uint256 newVestedAmount = vesting.getUnlockedAmount(user, uint64(block.timestamp));
        assertEq(newVestedAmount, total / 2); // 5_000e18 vested now
        assertGt(newVestedAmount, claimedAfter); // More vested than claimed

        // Attempt to shrink total below currently vested amount via batch (should revert)
        address[] memory users = new address[](1);
        users[0] = user;
        uint64[] memory startTimes = new uint64[](1);
        startTimes[0] = start;
        uint64[] memory cliffDurations = new uint64[](1);
        cliffDurations[0] = cliff;
        uint64[] memory vestingDurations = new uint64[](1);
        vestingDurations[0] = duration;
        uint256[] memory totals = new uint256[](1);
        totals[0] = newVestedAmount - 1; // Below vested

        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOVesting.InvalidSchedule.selector, start, cliff, duration));
        vesting.setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);
    }

    function test_SetScheduleBatch_MultipleUsers_OneBelowVested_Reverts() public {
        address u1 = user;
        address u2 = makeAddr("u2");
        uint64 start = uint64(block.timestamp + 1);
        uint64 cliff = 0;
        uint64 duration = 1_000;
        uint256 total = 10_000e18;

        // Fund contract and set schedules for both users
        vm.startPrank(admin);
        atwo.transfer(address(vesting), total * 2);
        vesting.setSchedule(u1, start, cliff, duration, total);
        vesting.setSchedule(u2, start, cliff, duration, total);
        vm.stopPrank();

        // Warp to middle of vesting period (50% vested)
        vm.warp(start + (duration / 2));
        uint256 vestedAmount = vesting.getUnlockedAmount(u1, uint64(block.timestamp));
        assertEq(vestedAmount, total / 2);

        // Attempt batch update: u1 with valid total, u2 with total below vested (should revert)
        address[] memory users = new address[](2);
        users[0] = u1;
        users[1] = u2;
        uint64[] memory startTimes = new uint64[](2);
        startTimes[0] = start;
        startTimes[1] = start;
        uint64[] memory cliffDurations = new uint64[](2);
        cliffDurations[0] = cliff;
        cliffDurations[1] = cliff;
        uint64[] memory vestingDurations = new uint64[](2);
        vestingDurations[0] = duration;
        vestingDurations[1] = duration;
        uint256[] memory totals = new uint256[](2);
        totals[0] = total; // Valid for u1
        totals[1] = vestedAmount - 1; // Invalid for u2 (below vested)

        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOVesting.InvalidSchedule.selector, start, cliff, duration));
        vesting.setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);
    }
}


