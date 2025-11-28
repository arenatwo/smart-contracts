// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {ATWOPresaleBaseTest, ATWOPresaleV2, IUUPSUpgradableCaller} from "./helpers/ATWOPresaleBase.t.sol";
import {ATWOUpgradeProxyTimelock} from "../../src/contracts/ATWOUpgradeProxyTimelock.sol";
import {IATWOPresale} from "../../src/interfaces/IATWOPresale.sol";
import {ATWOPresale} from "../../src/contracts/ATWOPresale.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract ATWOPresaleAdmin is ATWOPresaleBaseTest {

    // Mirror OZ AccessControl custom error for precise revert matching (account, role)
    error AccessControlUnauthorizedAccount(address account, bytes32 role);

    /*//////////////////////////////////////////////////////////////
                               PAUSABLE
    //////////////////////////////////////////////////////////////*/

    // Pause reverts when caller not pauser
    function test_Pause_RevertWhenCallerNotPauser() public {
        bytes32 pauserRole = presale.PAUSER_ROLE();
        vm.startPrank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, pauserRole));
        presale.pause();
        vm.stopPrank();
    }

    // Pause succeeds for pauser
    function test_Pause_SucceedsForPauser() public {
        assertFalse(presale.paused());
        vm.prank(admin);
        presale.pause();
        assertTrue(presale.paused());
    }

    // Unpause reverts when caller not unpauser
    function test_Unpause_RevertWhenCallerNotUnpauser() public {
        vm.prank(admin);
        presale.pause();
        assertTrue(presale.paused());

        bytes32 unpauserRole = presale.UNPAUSER_ROLE();
        vm.startPrank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, unpauserRole));
        presale.unpause();
        vm.stopPrank();
    }

    // Unpause succeeds for unpauser
    function test_Unpause_SucceedsForUnpauser() public {
        vm.prank(admin);
        presale.pause();
        assertTrue(presale.paused());

        vm.prank(admin);
        presale.unpause();
        assertFalse(presale.paused());
    }

    /*//////////////////////////////////////////////////////////////
                               SETTERS
    //////////////////////////////////////////////////////////////*/

    // Admin can set times, hard cap, allowlist and price, and treasury
    function test_Admin_Setters() public {
        // Create a new presale instance to test setters (since base setUp leaves sale Live)
        ATWOPresale impl = new ATWOPresale();
        bytes memory initData = abi.encodeCall(ATWOPresale.initialize, (admin));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        ATWOPresale p = ATWOPresale(address(proxy));
        
        // Set times while sale is NotStarted
        vm.prank(admin);
        p.setTimes(uint64(block.timestamp + 100), uint64(block.timestamp + 200));
        vm.prank(admin);
        p.setHardCapAtwo(123e18);
        vm.prank(admin);
        p.setTokenAllowed(address(0xBEEF), true);
        vm.prank(admin);
        p.setTokenPrice(address(0xBEEF), 42);
        vm.prank(admin);
        p.setTreasury(address(0xCAFE));
    }

    // Set times reverts when sale is Live
    function test_SetTimes_Reverts_SaleLive() public {
        // Base leaves sale Live; changing times should revert
        vm.prank(admin);
        vm.expectRevert(IATWOPresale.SaleLive.selector);
        presale.setTimes(uint64(block.timestamp + 1000), uint64(block.timestamp + 2000));
    }

    // Set times reverts when start >= end
    function test_SetTimes_Reverts_InvalidTimes() public {
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOPresale.InvalidTimes.selector, uint64(100), uint64(100)));
        presale.setTimes(100, 100);
    }

    // Set times reverts when sale has already started
    function test_SetTimes_Reverts_SaleAlreadyStarted() public {
        // Move out of live window to Ended status
        vm.warp(block.timestamp + 8 days);
        
        // Verify sale has ended
        assertEq(uint8(presale.status()), uint8(IATWOPresale.ATWOSaleStatus.Ended));
        
        // Try to change times after sale has started (should revert)
        vm.prank(admin);
        vm.expectRevert(IATWOPresale.SaleAlreadyStarted.selector);
        presale.setTimes(uint64(block.timestamp + 1000), uint64(block.timestamp + 2000));
    }

    // Set token price reverts when token not allowed
    function test_SetTokenPrice_Reverts_TokenNotAllowed() public {
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOPresale.TokenNotAllowed.selector, address(0xBEEF)));
        presale.setTokenPrice(address(0xBEEF), 1);
    }

    /*//////////////////////////////////////////////////////////////
                                  VIEWS
    //////////////////////////////////////////////////////////////*/

    // Status returns NotStarted, Live, then Ended
    function test_Status_Returns_NotStarted_Live_Ended() public {
        ATWOPresale impl = new ATWOPresale();
        bytes memory initData = abi.encodeCall(ATWOPresale.initialize, (admin));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        ATWOPresale p = ATWOPresale(address(proxy));

        vm.prank(admin);
        p.setTimes(uint64(block.timestamp + 100), uint64(block.timestamp + 200));
        assertEq(uint8(p.status()), uint8(IATWOPresale.ATWOSaleStatus.NotStarted));
        uint64 s = p.startTime();
        uint64 e = p.endTime();
        vm.warp(uint256(s) + 1);
        assertEq(uint8(p.status()), uint8(IATWOPresale.ATWOSaleStatus.Live));

        vm.warp(uint256(e) + 1);
        assertEq(uint8(p.status()), uint8(IATWOPresale.ATWOSaleStatus.Ended));
    }

    /*//////////////////////////////////////////////////////////////
                               UUPS UPGRADE
    //////////////////////////////////////////////////////////////*/

    // Upgrade reverts when caller is not admin
    function test_Upgrade_Reverts_WhenUnauthorized() public {
        ATWOPresaleV2 newImpl = new ATWOPresaleV2();
        bytes32 adminRole = presale.ADMIN_ROLE();

        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, adminRole));
        IUUPSUpgradableCaller(address(presale)).upgradeToAndCall(address(newImpl), "");
    }

    // Upgrade succeeds as admin and exposes new method
    function test_Upgrade_Succeeds_AsAdmin() public {
        ATWOPresaleV2 newImpl = new ATWOPresaleV2();

        vm.prank(admin);
        IUUPSUpgradableCaller(address(presale)).upgradeToAndCall(address(newImpl), "");

        uint256 v = ATWOPresaleV2(address(presale)).version();
        assertEq(v, 2);
    }

    /*//////////////////////////////////////////////////////////////
                           UPGRADE TIMELOCK
    //////////////////////////////////////////////////////////////*/

    // First upgrade succeeds immediately (no previous upgrade)
    function test_Upgrade_Succeeds_FirstUpgradeImmediately() public {
        ATWOPresaleV2 newImpl = new ATWOPresaleV2();
        
        // Verify lastUpgradeTime is 0 initially
        assertEq(presale.lastUpgradeTime(), 0);
        
        vm.prank(admin);
        IUUPSUpgradableCaller(address(presale)).upgradeToAndCall(address(newImpl), "");
        
        // Verify upgrade succeeded
        uint256 v = ATWOPresaleV2(address(presale)).version();
        assertEq(v, 2);
        
        // Verify lastUpgradeTime was updated
        assertEq(presale.lastUpgradeTime(), block.timestamp);
    }

    // Second upgrade reverts if timelock delay has not passed
    function test_Upgrade_Reverts_TimelockNotPassed() public {
        ATWOPresaleV2 newImpl1 = new ATWOPresaleV2();
        ATWOPresaleV2 newImpl2 = new ATWOPresaleV2();
        
        uint64 delay = presale.upgradeTimelockDelay();
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(presale)).upgradeToAndCall(address(newImpl1), "");
        
        // Get the actual lastUpgradeTime after first upgrade
        uint64 lastUpgradeTime = presale.lastUpgradeTime();
        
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
        IUUPSUpgradableCaller(address(presale)).upgradeToAndCall(address(newImpl2), "");
    }

    // Second upgrade succeeds after timelock delay has passed
    function test_Upgrade_Succeeds_AfterTimelockDelay() public {
        ATWOPresaleV2 newImpl1 = new ATWOPresaleV2();
        ATWOPresaleV2 newImpl2 = new ATWOPresaleV2();
        
        uint64 initialTime = uint64(block.timestamp);
        uint64 delay = presale.upgradeTimelockDelay();
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(presale)).upgradeToAndCall(address(newImpl1), "");
        
        // Warp to exactly when delay has passed
        vm.warp(initialTime + delay);
        
        // Second upgrade should succeed
        vm.prank(admin);
        IUUPSUpgradableCaller(address(presale)).upgradeToAndCall(address(newImpl2), "");
        
        // Verify upgrade succeeded
        uint256 v = ATWOPresaleV2(address(presale)).version();
        assertEq(v, 2);
        
        // Verify lastUpgradeTime was updated
        assertEq(presale.lastUpgradeTime(), initialTime + delay);
    }

    // Second upgrade succeeds after more than timelock delay has passed
    function test_Upgrade_Succeeds_AfterMoreThanTimelockDelay() public {
        ATWOPresaleV2 newImpl1 = new ATWOPresaleV2();
        ATWOPresaleV2 newImpl2 = new ATWOPresaleV2();
        
        uint64 initialTime = uint64(block.timestamp);
        uint64 delay = presale.upgradeTimelockDelay();
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(presale)).upgradeToAndCall(address(newImpl1), "");
        
        // Warp to well after delay has passed
        vm.warp(initialTime + delay + 1 days);
        
        // Second upgrade should succeed
        vm.prank(admin);
        IUUPSUpgradableCaller(address(presale)).upgradeToAndCall(address(newImpl2), "");
        
        // Verify upgrade succeeded
        uint256 v = ATWOPresaleV2(address(presale)).version();
        assertEq(v, 2);
    }

    // Admin can set upgrade timelock delay
    function test_SetUpgradeTimelockDelay_Succeeds() public {
        uint64 newDelay = 14 days;
        
        vm.prank(admin);
        presale.setUpgradeTimelockDelay(newDelay);
        
        assertEq(presale.upgradeTimelockDelay(), newDelay);
    }

    // Set upgrade timelock delay reverts when not admin
    function test_SetUpgradeTimelockDelay_Reverts_NotAdmin() public {
        bytes32 adminRole = presale.ADMIN_ROLE();
        
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, adminRole));
        presale.setUpgradeTimelockDelay(14 days);
    }

    // Upgrade with custom delay works correctly
    function test_Upgrade_WithCustomDelay() public {
        ATWOPresaleV2 newImpl1 = new ATWOPresaleV2();
        ATWOPresaleV2 newImpl2 = new ATWOPresaleV2();
        
        uint64 customDelay = 3 days;
        
        // Set custom delay
        vm.prank(admin);
        presale.setUpgradeTimelockDelay(customDelay);
        
        uint64 initialTime = uint64(block.timestamp);
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(presale)).upgradeToAndCall(address(newImpl1), "");
        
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
        IUUPSUpgradableCaller(address(presale)).upgradeToAndCall(address(newImpl2), "");
        
        // Warp to after custom delay (should succeed)
        vm.warp(initialTime + customDelay);
        vm.prank(admin);
        IUUPSUpgradableCaller(address(presale)).upgradeToAndCall(address(newImpl2), "");
        
        uint256 v = ATWOPresaleV2(address(presale)).version();
        assertEq(v, 2);
    }

    // Upgrade succeeds when timelock delay is reduced to a value that has already passed
    function test_Upgrade_Succeeds_WhenDelayReducedToPassedValue() public {
        ATWOPresaleV2 newImpl1 = new ATWOPresaleV2();
        ATWOPresaleV2 newImpl2 = new ATWOPresaleV2();
        
        uint64 initialDelay = presale.upgradeTimelockDelay(); // 7 days
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(presale)).upgradeToAndCall(address(newImpl1), "");
        
        uint64 lastUpgradeTime = presale.lastUpgradeTime();
        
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
        IUUPSUpgradableCaller(address(presale)).upgradeToAndCall(address(newImpl2), "");
        
        // Reduce delay to 2 days (which has already passed - 3 days > 2 days)
        uint64 newDelay = 2 days;
        vm.prank(admin);
        presale.setUpgradeTimelockDelay(newDelay);
        
        // Now upgrade should succeed because 3 days >= 2 days
        vm.prank(admin);
        IUUPSUpgradableCaller(address(presale)).upgradeToAndCall(address(newImpl2), "");
        
        uint256 v = ATWOPresaleV2(address(presale)).version();
        assertEq(v, 2);
        
        // Verify lastUpgradeTime was updated
        assertEq(presale.lastUpgradeTime(), lastUpgradeTime + 3 days);
    }

    // Upgrade succeeds when timelock delay is reduced to exactly the time that has passed
    function test_Upgrade_Succeeds_WhenDelayReducedToExactTimePassed() public {
        ATWOPresaleV2 newImpl1 = new ATWOPresaleV2();
        ATWOPresaleV2 newImpl2 = new ATWOPresaleV2();
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(presale)).upgradeToAndCall(address(newImpl1), "");
        
        uint64 lastUpgradeTime = presale.lastUpgradeTime();
        
        // Warp forward by exactly 3 days
        vm.warp(lastUpgradeTime + 3 days);
        
        // Reduce delay to exactly 3 days (the time that has passed)
        uint64 newDelay = 3 days;
        vm.prank(admin);
        presale.setUpgradeTimelockDelay(newDelay);
        
        // Upgrade should succeed because 3 days >= 3 days
        vm.prank(admin);
        IUUPSUpgradableCaller(address(presale)).upgradeToAndCall(address(newImpl2), "");
        
        uint256 v = ATWOPresaleV2(address(presale)).version();
        assertEq(v, 2);
    }

}


