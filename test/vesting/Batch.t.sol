// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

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

        vm.prank(admin);
        vm.expectEmit(true, false, false, true, address(vesting));
        emit IATWOVesting.ScheduleUpdated(u1, startTimes[0], cliffDurations[0], vestingDurations[0], totals[0]);
        vm.expectEmit(true, false, false, true, address(vesting));
        emit IATWOVesting.ScheduleUpdated(u2, startTimes[1], cliffDurations[1], vestingDurations[1], totals[1]);
        vesting.setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);

        (uint64 s1, uint64 c1, uint64 v1, uint256 t1, uint256 cl1) = vesting.scheduleByUser(u1);
        (uint64 s2, uint64 c2, uint64 v2, uint256 t2, uint256 cl2) = vesting.scheduleByUser(u2);
        assertEq(s1, startTimes[0]);
        assertEq(c1, cliffDurations[0]);
        assertEq(v1, vestingDurations[0]);
        assertEq(t1, totals[0]);
        assertEq(cl1, 0);
        assertEq(s2, startTimes[1]);
        assertEq(c2, cliffDurations[1]);
        assertEq(v2, vestingDurations[1]);
        assertEq(t2, totals[1]);
        assertEq(cl2, 0);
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

        vm.prank(admin);
        vesting.setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);

        (, , , , uint256 claimedAfter) = vesting.scheduleByUser(user);
        assertEq(claimedAfter, claimableMid);

        // Now try shrinking below claimed: should revert
        totals[0] = claimableMid - 1;
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOVesting.InvalidSchedule.selector, start, cliff, duration));
        vesting.setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);
    }
}


