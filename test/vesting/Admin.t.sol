// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ATWOVestingBaseTest} from "./helpers/ATWOVestingBase.t.sol";
import {ATWOVesting} from "../../src/contracts/ATWOVesting.sol";
import {IATWOVesting} from "../../src/interfaces/IATWOVesting.sol";
import {ATWOVestingV2, IUUPSUpgradableCaller} from "./helpers/ATWOVestingBase.t.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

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

        vm.prank(admin);
        vm.expectEmit(true, false, false, true, address(vesting));
        emit IATWOVesting.ScheduleUpdated(user, start, cliffDuration, vestingDuration, total);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, total);

        (uint64 sStart, uint64 sCliffDur, uint64 sVestDur, uint256 sTotal, uint256 sClaimed) = vesting.scheduleByUser(user);
        assertEq(sStart, start);
        assertEq(sCliffDur, cliffDuration);
        assertEq(sVestDur, vestingDuration);
        assertEq(sTotal, total);
        assertEq(sClaimed, 0);
    }

    function test_EmergencyWithdraw_Transfers() public {
        // Fund vesting directly via token transfer
        vm.prank(admin);
        atwo.transfer(address(vesting), 1_000e18);

        // Emergency withdraw
        address recipient = makeAddr("recipient");
        uint256 before = atwo.balanceOf(recipient);
        vm.prank(admin);
        vesting.emergencyWithdraw(recipient, 123e18);
        uint256 afterBal = atwo.balanceOf(recipient);
        assertEq(afterBal - before, 123e18);
    }

    function test_EmergencyWithdraw_Reverts_ZeroAddress() public {
        vm.prank(admin);
        vm.expectRevert(IATWOVesting.ZeroAddress.selector);
        vesting.emergencyWithdraw(address(0), 1);
    }

    function test_EmergencyWithdraw_Reverts_AmountZero() public {
        address recipient = makeAddr("recipient2");
        vm.prank(admin);
        vm.expectRevert(IATWOVesting.AmountZero.selector);
        vesting.emergencyWithdraw(recipient, 0);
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
}



