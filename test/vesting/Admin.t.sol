// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {ATWOVestingBaseTest} from "./helpers/ATWOVestingBase.t.sol";
import {ATWOVesting} from "../../src/contracts/ATWOVesting.sol";
import {IATWOVesting} from "../../src/interfaces/IATWOVesting.sol";
import {ATWOVestingV2, IUUPSUpgradableCaller} from "./helpers/ATWOVestingBase.t.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {ATWOUpgradeProxyTimelock} from "../../src/contracts/ATWOUpgradeProxyTimelock.sol";

contract ATWOVestingAdminTest is ATWOVestingBaseTest {

    // Mirror OZ AccessControl custom error for precise revert matching (account, role)
    error AccessControlUnauthorizedAccount(address account, bytes32 role);

    /*//////////////////////////////////////////////////////////////
                               INITIALIZE
    //////////////////////////////////////////////////////////////*/

    function test_Initialize_Reverts_ZeroAddress() public {
        ATWOVesting impl = new ATWOVesting();
        bytes memory bad1 = abi.encodeCall(ATWOVesting.initialize, (address(0), admin));
        vm.expectRevert(IATWOVesting.ZeroAddress.selector);
        new ERC1967Proxy(address(impl), bad1);

        bytes memory bad2 = abi.encodeCall(ATWOVesting.initialize, (address(atwo), address(0)));
        vm.expectRevert(IATWOVesting.ZeroAddress.selector);
        new ERC1967Proxy(address(impl), bad2);
    }

    /*//////////////////////////////////////////////////////////////
                                 PAUSABLE
    //////////////////////////////////////////////////////////////*/

    function test_Pause_RevertWhenCallerNotPauser() public {
        bytes32 pauserRole = vesting.PAUSER_ROLE();
        vm.startPrank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, pauserRole));
        vesting.pause();
        vm.stopPrank();
    }

    function test_Pause_SucceedsForPauser() public {
        assertFalse(vesting.paused());
        vm.prank(admin);
        vesting.pause();
        assertTrue(vesting.paused());
    }

    function test_Unpause_RevertWhenCallerNotUnpauser() public {
        vm.prank(admin);
        vesting.pause();
        assertTrue(vesting.paused());

        bytes32 unpauserRole = vesting.UNPAUSER_ROLE();
        vm.startPrank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, unpauserRole));
        vesting.unpause();
        vm.stopPrank();
    }

    function test_Unpause_SucceedsForUnpauser() public {
        vm.prank(admin);
        vesting.pause();
        vm.prank(admin);
        vesting.unpause();
        assertFalse(vesting.paused());
    }

    /*//////////////////////////////////////////////////////////////
                                   ADMIN
    //////////////////////////////////////////////////////////////*/

    function test_SetSchedule_Reverts_InvalidParams() public {
        uint64 start = uint64(block.timestamp + 100);
        uint64 cliffDuration = 100; // ok
        uint64 vestingDuration = 0; // invalid

        vm.startPrank(admin);
        // vestingDuration must be > 0
        vm.expectRevert(abi.encodeWithSelector(IATWOVesting.InvalidSchedule.selector, start, cliffDuration, vestingDuration));
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, 1_000e18);

        // startTime must be > 0
        vm.expectRevert(abi.encodeWithSelector(IATWOVesting.InvalidSchedule.selector, uint64(0), cliffDuration, uint64(365 days)));
        vesting.setSchedule(user, 0, cliffDuration, uint64(365 days), 1_000e18);
        vm.stopPrank();
    }

    function test_SetSchedule_Reverts_UserZeroAddress() public {
        uint64 start = uint64(block.timestamp + 100);
        uint64 cliffDuration = 10;
        uint64 vestingDuration = 100;

        vm.startPrank(admin);
        vm.expectRevert(IATWOVesting.ZeroAddress.selector);
        vesting.setSchedule(address(0), start, cliffDuration, vestingDuration, 1_000e18);
        vm.stopPrank();
    }

    function test_SetSchedule_Succeeds_Emits() public {
        uint64 start = uint64(block.timestamp + 100);
        uint64 cliffDuration = 50;
        uint64 vestingDuration = 1_000;
        uint256 total = 10_000e18;

        // Fund contract with sufficient balance
        vm.startPrank(admin);
        atwo.transfer(address(vesting), total);
        vm.expectEmit(true, false, false, true, address(vesting));
        emit IATWOVesting.ScheduleUpdated(user, start, cliffDuration, vestingDuration, total);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, total);
        vm.stopPrank();

        (uint64 sStart, uint64 sCliffDur, uint64 sVestDur, uint256 sTotal, uint256 sClaimed) = vesting.scheduleByUser(user);
        assertEq(sStart, start);
        assertEq(sCliffDur, cliffDuration);
        assertEq(sVestDur, vestingDuration);
        assertEq(sTotal, total);
        assertEq(sClaimed, 0);
    }

    function test_SetSchedule_Reverts_WhenTotalBelowAlreadyClaimed() public {
        uint64 start = uint64(block.timestamp + 1);
        uint64 cliffDuration = 0;
        uint64 vestingDuration = 10;
        uint256 total = 1_000e18;

        // Fund contract and set schedule
        vm.startPrank(admin);
        atwo.transfer(address(vesting), total);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, total);
        vm.stopPrank();

        // After end, user claims full amount
        vm.warp(start + vestingDuration + 1);
        vm.prank(user);
        vesting.claim();

        // Attempt to shrink total below already claimed
        vm.startPrank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOVesting.InvalidSchedule.selector, start, cliffDuration, vestingDuration));
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, total - 1);
        vm.stopPrank();
    }

    function test_SetSchedule_Reverts_WhenTotalBelowAlreadyVested_NotClaimed() public {
        uint64 start = uint64(block.timestamp + 1);
        uint64 cliffDuration = 0;
        uint64 vestingDuration = 1_000;
        uint256 total = 10_000e18;

        // Fund contract and set schedule
        vm.startPrank(admin);
        atwo.transfer(address(vesting), total);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, total);
        vm.stopPrank();

        // Warp to middle of vesting period (50% vested)
        vm.warp(start + (vestingDuration / 2));
        uint256 vestedAmount = vesting.getUnlockedAmount(user, uint64(block.timestamp));
        assertEq(vestedAmount, total / 2); // 50% should be vested

        // User hasn't claimed yet, but vested amount should be protected
        (, , , , uint256 claimedBefore) = vesting.scheduleByUser(user);
        assertEq(claimedBefore, 0); // Nothing claimed yet

        // Attempt to shrink total below already vested amount (should revert)
        vm.startPrank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOVesting.InvalidSchedule.selector, start, cliffDuration, vestingDuration));
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, vestedAmount - 1);
        vm.stopPrank();
    }

    function test_SetSchedule_Succeeds_WhenTotalEqualsVested() public {
        uint64 start = uint64(block.timestamp + 1);
        uint64 cliffDuration = 0;
        uint64 vestingDuration = 1_000;
        uint256 total = 10_000e18;

        // Fund contract and set schedule
        vm.startPrank(admin);
        atwo.transfer(address(vesting), total);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, total);
        vm.stopPrank();

        // Warp to middle of vesting period (50% vested)
        vm.warp(start + (vestingDuration / 2));
        uint256 vestedAmount = vesting.getUnlockedAmount(user, uint64(block.timestamp));
        assertEq(vestedAmount, total / 2);

        // Setting total equal to vested amount should succeed
        vm.prank(admin);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, vestedAmount);

        (, , , uint256 sTotal, uint256 sClaimed) = vesting.scheduleByUser(user);
        assertEq(sTotal, vestedAmount);
        assertEq(sClaimed, 0); // Claimed should be preserved
    }

    function test_SetSchedule_Succeeds_WhenTotalAboveVested() public {
        uint64 start = uint64(block.timestamp + 1);
        uint64 cliffDuration = 0;
        uint64 vestingDuration = 1_000;
        uint256 total = 10_000e18;

        // Fund contract and set schedule
        vm.startPrank(admin);
        atwo.transfer(address(vesting), total);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, total);
        vm.stopPrank();

        // Warp to middle of vesting period (50% vested)
        vm.warp(start + (vestingDuration / 2));
        uint256 vestedAmount = vesting.getUnlockedAmount(user, uint64(block.timestamp));
        assertEq(vestedAmount, total / 2);

        // Setting total above vested amount should succeed
        uint256 newTotal = vestedAmount + 1_000e18;
        vm.prank(admin);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, newTotal);

        (, , , uint256 sTotal, uint256 sClaimed) = vesting.scheduleByUser(user);
        assertEq(sTotal, newTotal);
        assertEq(sClaimed, 0); // Claimed should be preserved
    }

    function test_SetSchedule_Reverts_WhenTotalBelowVested_WithPartialClaim() public {
        uint64 start = uint64(block.timestamp + 1);
        uint64 cliffDuration = 0;
        uint64 vestingDuration = 1_000;
        uint256 total = 10_000e18;

        // Fund contract and set schedule
        vm.startPrank(admin);
        atwo.transfer(address(vesting), total);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, total);
        vm.stopPrank();

        // Warp to 25% of vesting period (25% vested = 2_500e18)
        vm.warp(start + (vestingDuration / 4));
        uint256 vestedAmount = vesting.getUnlockedAmount(user, uint64(block.timestamp));
        assertEq(vestedAmount, total / 4); // 2_500e18

        // User claims all available (2_500e18)
        vm.prank(user);
        vesting.claim();

        (, , , , uint256 claimedAfter) = vesting.scheduleByUser(user);
        assertEq(claimedAfter, vestedAmount); // User claimed all vested amount
        
        // Warp forward to 50% of vesting period (50% vested = 5_000e18)
        vm.warp(start + (vestingDuration / 2));
        uint256 newVestedAmount = vesting.getUnlockedAmount(user, uint64(block.timestamp));
        assertEq(newVestedAmount, total / 2); // 5_000e18 vested now
        assertGt(newVestedAmount, claimedAfter); // More vested than claimed

        // Attempt to shrink total below currently vested amount (should revert)
        // Even though claimed (2_500e18) < vested (5_000e18), we protect the vested amount
        vm.startPrank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOVesting.InvalidSchedule.selector, start, cliffDuration, vestingDuration));
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, newVestedAmount - 1);
        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                               UUPS UPGRADE
    //////////////////////////////////////////////////////////////*/

    function test_Upgrade_Reverts_WhenUnauthorized() public {
        ATWOVestingV2 newImpl = new ATWOVestingV2();
        bytes32 adminRole = vesting.ADMIN_ROLE();

        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, adminRole));
        IUUPSUpgradableCaller(address(vesting)).upgradeToAndCall(address(newImpl), "");
    }

    function test_Upgrade_Succeeds_AsAdmin() public {
        ATWOVestingV2 newImpl = new ATWOVestingV2();

        vm.prank(admin);
        IUUPSUpgradableCaller(address(vesting)).upgradeToAndCall(address(newImpl), "");

        uint256 v = ATWOVestingV2(address(vesting)).version();
        assertEq(v, 2);
    }

    /*//////////////////////////////////////////////////////////////
                           UPGRADE TIMELOCK
    //////////////////////////////////////////////////////////////*/

    // First upgrade succeeds immediately (no previous upgrade)
    function test_Upgrade_Succeeds_FirstUpgradeImmediately() public {
        ATWOVestingV2 newImpl = new ATWOVestingV2();
        
        // Verify lastUpgradeTime is 0 initially
        assertEq(vesting.lastUpgradeTime(), 0);
        
        vm.prank(admin);
        IUUPSUpgradableCaller(address(vesting)).upgradeToAndCall(address(newImpl), "");
        
        // Verify upgrade succeeded
        uint256 v = ATWOVestingV2(address(vesting)).version();
        assertEq(v, 2);
        
        // Verify lastUpgradeTime was updated
        assertEq(vesting.lastUpgradeTime(), block.timestamp);
    }

    // Second upgrade reverts if timelock delay has not passed
    function test_Upgrade_Reverts_TimelockNotPassed() public {
        ATWOVestingV2 newImpl1 = new ATWOVestingV2();
        ATWOVestingV2 newImpl2 = new ATWOVestingV2();
        
        uint64 delay = vesting.upgradeTimelockDelay();
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(vesting)).upgradeToAndCall(address(newImpl1), "");
        
        // Get the actual lastUpgradeTime after first upgrade
        uint64 lastUpgradeTime = vesting.lastUpgradeTime();
        
        // Warp to just before delay has passed (should still revert)
        vm.warp(lastUpgradeTime + delay - 1);
        
        // Try second upgrade before delay has passed (should revert)
        vm.prank(admin);
        vm.expectRevert(
            abi.encodeWithSelector(
                ATWOUpgradeProxyTimelock.UpgradeNotAuthorized.selector,
                address(newImpl2),
                lastUpgradeTime + delay,
                lastUpgradeTime + delay - 1
            )
        );
        IUUPSUpgradableCaller(address(vesting)).upgradeToAndCall(address(newImpl2), "");
    }

    // Second upgrade succeeds after timelock delay has passed
    function test_Upgrade_Succeeds_AfterTimelockDelay() public {
        ATWOVestingV2 newImpl1 = new ATWOVestingV2();
        ATWOVestingV2 newImpl2 = new ATWOVestingV2();
        
        uint64 initialTime = uint64(block.timestamp);
        uint64 delay = vesting.upgradeTimelockDelay();
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(vesting)).upgradeToAndCall(address(newImpl1), "");
        
        // Warp to exactly when delay has passed
        vm.warp(initialTime + delay);
        
        // Second upgrade should succeed
        vm.prank(admin);
        IUUPSUpgradableCaller(address(vesting)).upgradeToAndCall(address(newImpl2), "");
        
        // Verify upgrade succeeded
        uint256 v = ATWOVestingV2(address(vesting)).version();
        assertEq(v, 2);
        
        // Verify lastUpgradeTime was updated
        assertEq(vesting.lastUpgradeTime(), initialTime + delay);
    }

    // Admin can set upgrade timelock delay
    function test_SetUpgradeTimelockDelay_Succeeds() public {
        uint64 newDelay = 14 days;
        
        vm.prank(admin);
        vesting.setUpgradeTimelockDelay(newDelay);
        
        assertEq(vesting.upgradeTimelockDelay(), newDelay);
    }

    // Set upgrade timelock delay reverts when not admin
    function test_SetUpgradeTimelockDelay_Reverts_NotAdmin() public {
        bytes32 adminRole = vesting.ADMIN_ROLE();
        
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, adminRole));
        vesting.setUpgradeTimelockDelay(14 days);
    }

    // Upgrade succeeds when timelock delay is reduced to a value that has already passed
    function test_Upgrade_Succeeds_WhenDelayReducedToPassedValue() public {
        ATWOVestingV2 newImpl1 = new ATWOVestingV2();
        ATWOVestingV2 newImpl2 = new ATWOVestingV2();
        
        uint64 initialDelay = vesting.upgradeTimelockDelay(); // 1 day
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(vesting)).upgradeToAndCall(address(newImpl1), "");
        
        uint64 lastUpgradeTime = vesting.lastUpgradeTime();
        
        // Warp forward by 12 hours (less than the 1 day delay)
        vm.warp(lastUpgradeTime + 12 hours);
        
        // Try upgrade with original delay (should revert - only 12 hours passed, need 1 day)
        vm.prank(admin);
        vm.expectRevert(
            abi.encodeWithSelector(
                ATWOUpgradeProxyTimelock.UpgradeNotAuthorized.selector,
                address(newImpl2),
                lastUpgradeTime + initialDelay,
                lastUpgradeTime + 12 hours
            )
        );
        IUUPSUpgradableCaller(address(vesting)).upgradeToAndCall(address(newImpl2), "");
        
        // Reduce delay to 6 hours (which has already passed - 12 hours > 6 hours)
        uint64 newDelay = 6 hours;
        vm.prank(admin);
        vesting.setUpgradeTimelockDelay(newDelay);
        
        // Now upgrade should succeed because 12 hours >= 6 hours
        vm.prank(admin);
        IUUPSUpgradableCaller(address(vesting)).upgradeToAndCall(address(newImpl2), "");
        
        uint256 v = ATWOVestingV2(address(vesting)).version();
        assertEq(v, 2);
        
        // Verify lastUpgradeTime was updated
        assertEq(vesting.lastUpgradeTime(), lastUpgradeTime + 12 hours);
    }

    /*//////////////////////////////////////////////////////////////
                        BALANCE VALIDATION TESTS
    //////////////////////////////////////////////////////////////*/

    function test_SetSchedule_Reverts_InsufficientBalance() public {
        uint64 start = uint64(block.timestamp + 100);
        uint64 cliffDuration = 0;
        uint64 vestingDuration = 1_000;
        uint256 total = 10_000e18;

        // Fund contract with less than required
        uint256 contractBalance = 5_000e18;
        vm.prank(admin);
        atwo.transfer(address(vesting), contractBalance);

        // Attempt to set schedule with total exceeding balance
        vm.startPrank(admin);
        vm.expectRevert(
            abi.encodeWithSelector(
                IATWOVesting.InsufficientBalance.selector,
                total, // required
                contractBalance // available
            )
        );
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, total);
        vm.stopPrank();
    }

    function test_SetSchedule_Succeeds_WithSufficientBalance() public {
        uint64 start = uint64(block.timestamp + 100);
        uint64 cliffDuration = 0;
        uint64 vestingDuration = 1_000;
        uint256 total = 10_000e18;

        // Fund contract with sufficient balance
        uint256 contractBalance = 10_000e18;
        vm.prank(admin);
        atwo.transfer(address(vesting), contractBalance);

        // Set schedule should succeed
        vm.prank(admin);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, total);

        // Verify total obligations updated
        assertEq(vesting.totalVestingObligations(), total);
    }

    function test_SetSchedule_Succeeds_WithExactBalance() public {
        uint64 start = uint64(block.timestamp + 100);
        uint64 cliffDuration = 0;
        uint64 vestingDuration = 1_000;
        uint256 total = 10_000e18;

        // Fund contract with exact balance needed
        vm.prank(admin);
        atwo.transfer(address(vesting), total);

        // Set schedule should succeed
        vm.prank(admin);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, total);

        assertEq(vesting.totalVestingObligations(), total);
    }

    function test_SetSchedule_Reverts_WhenUpdatingExceedsBalance() public {
        uint64 start = uint64(block.timestamp + 100);
        uint64 cliffDuration = 0;
        uint64 vestingDuration = 1_000;
        uint256 initialTotal = 5_000e18;
        uint256 newTotal = 10_000e18;

        // Fund contract with initial balance
        vm.startPrank(admin);
        atwo.transfer(address(vesting), initialTotal);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, initialTotal);
        vm.stopPrank();

        // Verify initial obligations
        assertEq(vesting.totalVestingObligations(), initialTotal);

        // Attempt to increase schedule total without adding more balance
        vm.startPrank(admin);
        vm.expectRevert(
            abi.encodeWithSelector(
                IATWOVesting.InsufficientBalance.selector,
                newTotal, // required
                initialTotal // available
            )
        );
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, newTotal);
        vm.stopPrank();
    }

    function test_SetSchedule_Succeeds_WhenUpdatingWithSufficientBalance() public {
        uint64 start = uint64(block.timestamp + 100);
        uint64 cliffDuration = 0;
        uint64 vestingDuration = 1_000;
        uint256 initialTotal = 5_000e18;
        uint256 newTotal = 10_000e18;

        // Fund contract with initial balance
        vm.startPrank(admin);
        atwo.transfer(address(vesting), initialTotal);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, initialTotal);
        vm.stopPrank();

        // Add more balance to cover increased obligations
        vm.prank(admin);
        atwo.transfer(address(vesting), newTotal - initialTotal);

        // Update schedule should succeed
        vm.prank(admin);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, newTotal);

        assertEq(vesting.totalVestingObligations(), newTotal);
    }

    function test_SetSchedule_Succeeds_WhenReducingTotal() public {
        uint64 start = uint64(block.timestamp + 100);
        uint64 cliffDuration = 0;
        uint64 vestingDuration = 1_000;
        uint256 initialTotal = 10_000e18;
        uint256 newTotal = 5_000e18;

        // Fund contract with initial balance
        vm.startPrank(admin);
        atwo.transfer(address(vesting), initialTotal);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, initialTotal);
        vm.stopPrank();

        // Reduce schedule total (should succeed as long as newTotal >= vested)
        vm.prank(admin);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, newTotal);

        assertEq(vesting.totalVestingObligations(), newTotal);
    }

    function test_SetScheduleBatch_Reverts_InsufficientBalance() public {
        address u1 = user;
        address u2 = makeAddr("u2");

        uint64 start = uint64(block.timestamp + 100);
        uint64 cliffDuration = 0;
        uint64 vestingDuration = 1_000;
        uint256 total1 = 5_000e18;
        uint256 total2 = 5_000e18;
        uint256 totalObligations = total1 + total2;

        // Fund contract with less than required
        uint256 contractBalance = 7_000e18;
        vm.prank(admin);
        atwo.transfer(address(vesting), contractBalance);

        address[] memory users = new address[](2);
        users[0] = u1;
        users[1] = u2;

        uint64[] memory startTimes = new uint64[](2);
        startTimes[0] = start;
        startTimes[1] = start;

        uint64[] memory cliffDurations = new uint64[](2);
        cliffDurations[0] = cliffDuration;
        cliffDurations[1] = cliffDuration;

        uint64[] memory vestingDurations = new uint64[](2);
        vestingDurations[0] = vestingDuration;
        vestingDurations[1] = vestingDuration;

        uint256[] memory totals = new uint256[](2);
        totals[0] = total1;
        totals[1] = total2;

        vm.startPrank(admin);
        vm.expectRevert(
            abi.encodeWithSelector(
                IATWOVesting.InsufficientBalance.selector,
                totalObligations, // required
                contractBalance // available
            )
        );
        vesting.setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);
        vm.stopPrank();
    }

    function test_SetScheduleBatch_Succeeds_WithSufficientBalance() public {
        address u1 = user;
        address u2 = makeAddr("u2");

        uint64 start = uint64(block.timestamp + 100);
        uint64 cliffDuration = 0;
        uint64 vestingDuration = 1_000;
        uint256 total1 = 5_000e18;
        uint256 total2 = 5_000e18;
        uint256 totalObligations = total1 + total2;

        // Fund contract with sufficient balance
        vm.prank(admin);
        atwo.transfer(address(vesting), totalObligations);

        address[] memory users = new address[](2);
        users[0] = u1;
        users[1] = u2;

        uint64[] memory startTimes = new uint64[](2);
        startTimes[0] = start;
        startTimes[1] = start;

        uint64[] memory cliffDurations = new uint64[](2);
        cliffDurations[0] = cliffDuration;
        cliffDurations[1] = cliffDuration;

        uint64[] memory vestingDurations = new uint64[](2);
        vestingDurations[0] = vestingDuration;
        vestingDurations[1] = vestingDuration;

        uint256[] memory totals = new uint256[](2);
        totals[0] = total1;
        totals[1] = total2;

        vm.prank(admin);
        vesting.setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);

        assertEq(vesting.totalVestingObligations(), totalObligations);
    }

    function test_SetScheduleBatch_Reverts_WhenUpdatingExceedsBalance() public {
        address u1 = user;
        address u2 = makeAddr("u2");

        uint64 start = uint64(block.timestamp + 100);
        uint64 cliffDuration = 0;
        uint64 vestingDuration = 1_000;
        uint256 initialTotal1 = 3_000e18;
        uint256 initialTotal2 = 2_000e18;
        uint256 initialTotalObligations = initialTotal1 + initialTotal2;

        // Fund contract with initial balance
        vm.startPrank(admin);
        atwo.transfer(address(vesting), initialTotalObligations);
        
        address[] memory users = new address[](2);
        users[0] = u1;
        users[1] = u2;
        uint64[] memory startTimes = new uint64[](2);
        startTimes[0] = start;
        startTimes[1] = start;
        uint64[] memory cliffDurations = new uint64[](2);
        cliffDurations[0] = cliffDuration;
        cliffDurations[1] = cliffDuration;
        uint64[] memory vestingDurations = new uint64[](2);
        vestingDurations[0] = vestingDuration;
        vestingDurations[1] = vestingDuration;
        uint256[] memory totals = new uint256[](2);
        totals[0] = initialTotal1;
        totals[1] = initialTotal2;
        
        vesting.setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);
        vm.stopPrank();

        // Attempt to increase totals without adding more balance
        uint256 newTotal1 = 5_000e18;
        uint256 newTotal2 = 5_000e18;
        uint256 newTotalObligations = newTotal1 + newTotal2;
        
        totals[0] = newTotal1;
        totals[1] = newTotal2;

        vm.startPrank(admin);
        vm.expectRevert(
            abi.encodeWithSelector(
                IATWOVesting.InsufficientBalance.selector,
                newTotalObligations, // required
                initialTotalObligations // available
            )
        );
        vesting.setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);
        vm.stopPrank();
    }

    function test_SetScheduleBatch_Succeeds_WhenUpdatingWithSufficientBalance() public {
        address u1 = user;
        address u2 = makeAddr("u2");

        uint64 start = uint64(block.timestamp + 100);
        uint64 cliffDuration = 0;
        uint64 vestingDuration = 1_000;
        uint256 initialTotal1 = 3_000e18;
        uint256 initialTotal2 = 2_000e18;
        uint256 initialTotalObligations = initialTotal1 + initialTotal2;

        // Fund contract with initial balance
        vm.startPrank(admin);
        atwo.transfer(address(vesting), initialTotalObligations);
        
        address[] memory users = new address[](2);
        users[0] = u1;
        users[1] = u2;
        uint64[] memory startTimes = new uint64[](2);
        startTimes[0] = start;
        startTimes[1] = start;
        uint64[] memory cliffDurations = new uint64[](2);
        cliffDurations[0] = cliffDuration;
        cliffDurations[1] = cliffDuration;
        uint64[] memory vestingDurations = new uint64[](2);
        vestingDurations[0] = vestingDuration;
        vestingDurations[1] = vestingDuration;
        uint256[] memory totals = new uint256[](2);
        totals[0] = initialTotal1;
        totals[1] = initialTotal2;
        
        vesting.setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);
        vm.stopPrank();

        // Increase totals and add more balance
        uint256 newTotal1 = 5_000e18;
        uint256 newTotal2 = 5_000e18;
        uint256 newTotalObligations = newTotal1 + newTotal2;
        
        // Add additional balance
        vm.prank(admin);
        atwo.transfer(address(vesting), newTotalObligations - initialTotalObligations);
        
        totals[0] = newTotal1;
        totals[1] = newTotal2;

        vm.prank(admin);
        vesting.setScheduleBatch(users, startTimes, cliffDurations, vestingDurations, totals);

        assertEq(vesting.totalVestingObligations(), newTotalObligations);
    }

    function test_SetSchedule_ConsidersExistingObligations() public {
        address u1 = user;
        address u2 = makeAddr("u2");

        uint64 start = uint64(block.timestamp + 100);
        uint64 cliffDuration = 0;
        uint64 vestingDuration = 1_000;
        uint256 total1 = 5_000e18;
        uint256 total2 = 5_000e18;
        uint256 totalObligations = total1 + total2;

        // Fund contract with sufficient balance for both
        vm.startPrank(admin);
        atwo.transfer(address(vesting), totalObligations);
        
        // Set first schedule
        vesting.setSchedule(u1, start, cliffDuration, vestingDuration, total1);
        assertEq(vesting.totalVestingObligations(), total1);
        
        // Set second schedule (should succeed as balance covers both)
        vesting.setSchedule(u2, start, cliffDuration, vestingDuration, total2);
        assertEq(vesting.totalVestingObligations(), totalObligations);
        vm.stopPrank();
    }
}



