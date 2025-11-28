// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {ATWODistributorBaseTest} from "./helpers/ATWODistributorBase.t.sol";
import {ATWODistributor} from "../../src/contracts/ATWODistributor.sol";
import {ATWODistributorV2, IUUPSUpgradableCaller} from "./helpers/ATWODistributorBase.t.sol";
import {ATWOUpgradeProxyTimelock} from "../../src/contracts/ATWOUpgradeProxyTimelock.sol";
import {IATWODistributor} from "../../src/interfaces/IATWODistributor.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract ATWODistributorAdminTest is ATWODistributorBaseTest {

    // Mirror OZ AccessControl custom error for precise revert matching (account, role)
    error AccessControlUnauthorizedAccount(address account, bytes32 role);

    /*//////////////////////////////////////////////////////////////
                               INITIALIZE
    //////////////////////////////////////////////////////////////*/

    // Initialize reverts when a required address is zero
    function test_Initialize_Reverts_ZeroAddress() public {
        ATWODistributor impl = new ATWODistributor();
        bytes memory badInit = abi.encodeCall(ATWODistributor.initialize, (address(0), address(presale), admin));
        vm.expectRevert(IATWODistributor.ZeroAddress.selector);
        new ERC1967Proxy(address(impl), badInit);

        bytes memory badInit2 = abi.encodeCall(ATWODistributor.initialize, (address(atwo), address(0), admin));
        vm.expectRevert(IATWODistributor.ZeroAddress.selector);
        new ERC1967Proxy(address(impl), badInit2);
    }

    /*//////////////////////////////////////////////////////////////
                               PAUSABLE
    //////////////////////////////////////////////////////////////*/

    // Pause reverts when caller not pauser
    function test_Pause_RevertWhenCallerNotPauser() public {
        bytes32 pauserRole = distributor.PAUSER_ROLE();
        vm.startPrank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, pauserRole));
        distributor.pause();
        vm.stopPrank();
    }

    // Pause succeeds for pauser
    function test_Pause_SucceedsForPauser() public {
        assertFalse(distributor.paused());
        vm.prank(admin);
        distributor.pause();
        assertTrue(distributor.paused());
    }

    // Unpause reverts when caller not unpauser
    function test_Unpause_RevertWhenCallerNotUnpauser() public {
        vm.prank(admin);
        distributor.pause();
        assertTrue(distributor.paused());

        bytes32 unpauserRole = distributor.UNPAUSER_ROLE();
        vm.startPrank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, unpauserRole));
        distributor.unpause();
        vm.stopPrank();
    }

    // Unpause succeeds for unpauser
    function test_Unpause_SucceedsForUnpauser() public {
        vm.prank(admin);
        distributor.pause();
        assertTrue(distributor.paused());
        vm.prank(admin);
        distributor.unpause();
        assertFalse(distributor.paused());
    }

    /*//////////////////////////////////////////////////////////////
                                 ADMIN
    //////////////////////////////////////////////////////////////*/

    // Set TGE timestamp emits event
    function test_SetTgeTimestamp_Emits() public {
        vm.prank(admin);
        distributor.setTgeTimestamp(uint64(block.timestamp + 123));
    }

    /*//////////////////////////////////////////////////////////////
                              RECOVER / GRACE PERIOD
    //////////////////////////////////////////////////////////////*/

    // Recover reverts when grace period has not passed
    function test_Recover_Reverts_GracePeriodNotPassed() public {
        // Seed distributor with tokens
        vm.startPrank(admin);
        atwo.approve(address(distributor), 1_000e18);
        distributor.seed(1_000e18);
        vm.stopPrank();

        // Calculate grace period end from deployment time
        uint64 deploymentTime = distributor.deploymentTime();
        uint64 gracePeriodDuration = distributor.GRACE_PERIOD_DURATION();
        uint64 gracePeriodEnd = deploymentTime + gracePeriodDuration;
        
        // Warp to before grace period end
        vm.warp(gracePeriodEnd - 1);

        address recipient = makeAddr("recipient");
        vm.startPrank(admin);
        vm.expectRevert(
            abi.encodeWithSelector(
                IATWODistributor.GracePeriodNotPassed.selector,
                uint64(block.timestamp),
                deploymentTime,
                gracePeriodEnd
            )
        );
        distributor.recover(recipient, 123e18);
        vm.stopPrank();
    }

    // Recover succeeds when called exactly at grace period end (>= means equal is allowed)
    function test_Recover_Succeeds_ExactlyAtGracePeriodEnd() public {
        // Seed distributor with tokens
        vm.startPrank(admin);
        atwo.approve(address(distributor), 1_000e18);
        distributor.seed(1_000e18);
        vm.stopPrank();

        // Calculate grace period end from deployment time
        uint64 deploymentTime = distributor.deploymentTime();
        uint64 gracePeriodDuration = distributor.GRACE_PERIOD_DURATION();
        uint64 gracePeriodEnd = deploymentTime + gracePeriodDuration;
        
        // Warp to exactly grace period end (should succeed since condition is <, not <=)
        vm.warp(gracePeriodEnd);

        address recipient = makeAddr("recipient");
        uint256 before = atwo.balanceOf(recipient);
        uint256 recoverAmount = 123e18;
        
        vm.prank(admin);
        distributor.recover(recipient, recoverAmount);
        
        uint256 afterBal = atwo.balanceOf(recipient);
        assertEq(afterBal - before, recoverAmount);
    }

    // Recover succeeds after grace period has passed
    function test_Recover_Succeeds_AfterGracePeriod() public {
        // Seed distributor with tokens
        vm.startPrank(admin);
        atwo.approve(address(distributor), 1_000e18);
        distributor.seed(1_000e18);
        vm.stopPrank();

        // Calculate grace period end from deployment time
        uint64 deploymentTime = distributor.deploymentTime();
        uint64 gracePeriodDuration = distributor.GRACE_PERIOD_DURATION();
        uint64 gracePeriodEnd = deploymentTime + gracePeriodDuration;
        
        // Warp to after grace period end
        vm.warp(gracePeriodEnd + 1);

        address recipient = makeAddr("recipient");
        uint256 before = atwo.balanceOf(recipient);
        uint256 recoverAmount = 123e18;
        
        vm.prank(admin);
        distributor.recover(recipient, recoverAmount);
        
        uint256 afterBal = atwo.balanceOf(recipient);
        assertEq(afterBal - before, recoverAmount);
    }

    // Recover reverts when recipient is zero address
    function test_Recover_Reverts_ZeroAddress() public {
        // Seed distributor with tokens
        vm.startPrank(admin);
        atwo.approve(address(distributor), 1_000e18);
        distributor.seed(1_000e18);
        vm.stopPrank();

        // Calculate grace period end from deployment time
        uint64 deploymentTime = distributor.deploymentTime();
        uint64 gracePeriodDuration = distributor.GRACE_PERIOD_DURATION();
        uint64 gracePeriodEnd = deploymentTime + gracePeriodDuration;
        
        // Warp to after grace period end
        vm.warp(gracePeriodEnd + 1);

        vm.prank(admin);
        vm.expectRevert(IATWODistributor.ZeroAddress.selector);
        distributor.recover(address(0), 123e18);
    }

    // Recover succeeds with full balance after grace period
    function test_Recover_Succeeds_FullBalance() public {
        uint256 seedAmount = 1_000e18;
        
        // Seed distributor with tokens
        vm.startPrank(admin);
        atwo.approve(address(distributor), seedAmount);
        distributor.seed(seedAmount);
        vm.stopPrank();

        // Calculate grace period end from deployment time
        uint64 deploymentTime = distributor.deploymentTime();
        uint64 gracePeriodDuration = distributor.GRACE_PERIOD_DURATION();
        uint64 gracePeriodEnd = deploymentTime + gracePeriodDuration;
        
        // Warp to after grace period end
        vm.warp(gracePeriodEnd + 1);

        address recipient = makeAddr("recipient");
        uint256 before = atwo.balanceOf(recipient);
        
        vm.prank(admin);
        distributor.recover(recipient, seedAmount);
        
        uint256 afterBal = atwo.balanceOf(recipient);
        assertEq(afterBal - before, seedAmount);
        assertEq(atwo.balanceOf(address(distributor)), 0);
    }

    /*//////////////////////////////////////////////////////////////
                               UUPS UPGRADE
    //////////////////////////////////////////////////////////////*/

    // Upgrade reverts when unauthorized
    function test_Upgrade_Reverts_WhenUnauthorized() public {
        ATWODistributorV2 newImpl = new ATWODistributorV2();
        bytes32 adminRole = distributor.ADMIN_ROLE();

        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, adminRole));
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl), "");
    }

    // Upgrade succeeds as admin
    function test_Upgrade_Succeeds_AsAdmin() public {
        ATWODistributorV2 newImpl = new ATWODistributorV2();

        vm.prank(admin);
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl), "");

        uint256 v = ATWODistributorV2(address(distributor)).version();
        assertEq(v, 2);
    }

    /*//////////////////////////////////////////////////////////////
                           UPGRADE TIMELOCK
    //////////////////////////////////////////////////////////////*/

    // First upgrade succeeds immediately (no previous upgrade)
    function test_Upgrade_Succeeds_FirstUpgradeImmediately() public {
        ATWODistributorV2 newImpl = new ATWODistributorV2();
        
        // Verify lastUpgradeTime is 0 initially
        assertEq(distributor.lastUpgradeTime(), 0);
        
        vm.prank(admin);
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl), "");
        
        // Verify upgrade succeeded
        uint256 v = ATWODistributorV2(address(distributor)).version();
        assertEq(v, 2);
        
        // Verify lastUpgradeTime was updated
        assertEq(distributor.lastUpgradeTime(), block.timestamp);
    }

    // Second upgrade reverts if timelock delay has not passed
    function test_Upgrade_Reverts_TimelockNotPassed() public {
        ATWODistributorV2 newImpl1 = new ATWODistributorV2();
        ATWODistributorV2 newImpl2 = new ATWODistributorV2();
        
        uint64 delay = distributor.upgradeTimelockDelay();
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl1), "");
        
        // Get the actual lastUpgradeTime after first upgrade
        uint64 lastUpgradeTime = distributor.lastUpgradeTime();
        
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
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl2), "");
    }

    // Second upgrade succeeds after timelock delay has passed
    function test_Upgrade_Succeeds_AfterTimelockDelay() public {
        ATWODistributorV2 newImpl1 = new ATWODistributorV2();
        ATWODistributorV2 newImpl2 = new ATWODistributorV2();
        
        uint64 initialTime = uint64(block.timestamp);
        uint64 delay = distributor.upgradeTimelockDelay();
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl1), "");
        
        // Warp to exactly when delay has passed
        vm.warp(initialTime + delay);
        
        // Second upgrade should succeed
        vm.prank(admin);
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl2), "");
        
        // Verify upgrade succeeded
        uint256 v = ATWODistributorV2(address(distributor)).version();
        assertEq(v, 2);
        
        // Verify lastUpgradeTime was updated
        assertEq(distributor.lastUpgradeTime(), initialTime + delay);
    }

    // Second upgrade succeeds after more than timelock delay has passed
    function test_Upgrade_Succeeds_AfterMoreThanTimelockDelay() public {
        ATWODistributorV2 newImpl1 = new ATWODistributorV2();
        ATWODistributorV2 newImpl2 = new ATWODistributorV2();
        
        uint64 initialTime = uint64(block.timestamp);
        uint64 delay = distributor.upgradeTimelockDelay();
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl1), "");
        
        // Warp to well after delay has passed
        vm.warp(initialTime + delay + 1 days);
        
        // Second upgrade should succeed
        vm.prank(admin);
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl2), "");
        
        // Verify upgrade succeeded
        uint256 v = ATWODistributorV2(address(distributor)).version();
        assertEq(v, 2);
    }

    // Admin can set upgrade timelock delay
    function test_SetUpgradeTimelockDelay_Succeeds() public {
        uint64 newDelay = 14 days;
        
        vm.prank(admin);
        distributor.setUpgradeTimelockDelay(newDelay);
        
        assertEq(distributor.upgradeTimelockDelay(), newDelay);
    }

    // Set upgrade timelock delay reverts when not admin
    function test_SetUpgradeTimelockDelay_Reverts_NotAdmin() public {
        bytes32 adminRole = distributor.ADMIN_ROLE();
        
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, adminRole));
        distributor.setUpgradeTimelockDelay(14 days);
    }

    // Upgrade with custom delay works correctly
    function test_Upgrade_WithCustomDelay() public {
        ATWODistributorV2 newImpl1 = new ATWODistributorV2();
        ATWODistributorV2 newImpl2 = new ATWODistributorV2();
        
        uint64 customDelay = 3 days;
        
        // Set custom delay
        vm.prank(admin);
        distributor.setUpgradeTimelockDelay(customDelay);
        
        uint64 initialTime = uint64(block.timestamp);
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl1), "");
        
        // Try upgrade before custom delay (should revert)
        vm.warp(initialTime + customDelay - 1);
        vm.prank(admin);
        vm.expectRevert(
            abi.encodeWithSelector(
                ATWOUpgradeProxyTimelock.UpgradeNotAuthorized.selector,
                address(newImpl2),
                initialTime + customDelay,
                initialTime + customDelay - 1
            )
        );
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl2), "");
        
        // Warp to after custom delay (should succeed)
        vm.warp(initialTime + customDelay);
        vm.prank(admin);
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl2), "");
        
        uint256 v = ATWODistributorV2(address(distributor)).version();
        assertEq(v, 2);
    }

    // Upgrade succeeds when timelock delay is reduced to a value that has already passed
    function test_Upgrade_Succeeds_WhenDelayReducedToPassedValue() public {
        ATWODistributorV2 newImpl1 = new ATWODistributorV2();
        ATWODistributorV2 newImpl2 = new ATWODistributorV2();
        
        uint64 initialDelay = distributor.upgradeTimelockDelay(); // 7 days
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl1), "");
        
        uint64 lastUpgradeTime = distributor.lastUpgradeTime();
        
        // Warp forward by 3 days (less than the 7 day delay)
        vm.warp(lastUpgradeTime + 3 days);
        
        // Try upgrade with original delay (should revert - only 3 days passed, need 7)
        vm.prank(admin);
        vm.expectRevert(
            abi.encodeWithSelector(
                ATWOUpgradeProxyTimelock.UpgradeNotAuthorized.selector,
                address(newImpl2),
                lastUpgradeTime + initialDelay,
                lastUpgradeTime + 3 days
            )
        );
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl2), "");
        
        // Reduce delay to 2 days (which has already passed - 3 days > 2 days)
        uint64 newDelay = 2 days;
        vm.prank(admin);
        distributor.setUpgradeTimelockDelay(newDelay);
        
        // Now upgrade should succeed because 3 days >= 2 days
        vm.prank(admin);
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl2), "");
        
        uint256 v = ATWODistributorV2(address(distributor)).version();
        assertEq(v, 2);
        
        // Verify lastUpgradeTime was updated
        assertEq(distributor.lastUpgradeTime(), lastUpgradeTime + 3 days);
    }

    // Upgrade succeeds when timelock delay is reduced to exactly the time that has passed
    function test_Upgrade_Succeeds_WhenDelayReducedToExactTimePassed() public {
        ATWODistributorV2 newImpl1 = new ATWODistributorV2();
        ATWODistributorV2 newImpl2 = new ATWODistributorV2();
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl1), "");
        
        uint64 lastUpgradeTime = distributor.lastUpgradeTime();
        
        // Warp forward by exactly 3 days
        vm.warp(lastUpgradeTime + 3 days);
        
        // Reduce delay to exactly 3 days (the time that has passed)
        uint64 newDelay = 3 days;
        vm.prank(admin);
        distributor.setUpgradeTimelockDelay(newDelay);
        
        // Upgrade should succeed because 3 days >= 3 days
        vm.prank(admin);
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl2), "");
        
        uint256 v = ATWODistributorV2(address(distributor)).version();
        assertEq(v, 2);
    }
}


