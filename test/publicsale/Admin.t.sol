// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {ATWOPublicSaleBaseTest, ATWOPublicSaleV2, IUUPSUpgradableCaller} from "./helpers/ATWOPublicSaleBase.t.sol";
import {IATWOPublicSale} from "../../src/interfaces/IATWOPublicSale.sol";
import {ATWOPublicSale} from "../../src/contracts/ATWOPublicSale.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {ATWOUpgradeProxyTimelock} from "../../src/contracts/ATWOUpgradeProxyTimelock.sol";

contract ATWOPublicSaleAdminTest is ATWOPublicSaleBaseTest {

    // Mirror OZ AccessControl custom error for precise revert matching (account, role)
    error AccessControlUnauthorizedAccount(address account, bytes32 role);

    /*//////////////////////////////////////////////////////////////
                               INITIALIZE
    //////////////////////////////////////////////////////////////*/

    // Initialize reverts when token or admin is zero address
    function test_Initialize_Reverts_ZeroAddress() public {
        ATWOPublicSale impl = new ATWOPublicSale();
        bytes memory initData = abi.encodeCall(ATWOPublicSale.initialize, (address(0), address(0xBEEF)));
        vm.expectRevert(IATWOPublicSale.ZeroAddress.selector);
        new ERC1967Proxy(address(impl), initData);
    }

    /*//////////////////////////////////////////////////////////////
                               PAUSABLE
    //////////////////////////////////////////////////////////////*/

    // Admin can pause and unpause
    function test_Admin_CanPauseUnpause() public {
        vm.prank(admin);
        sale.pause();
        vm.prank(admin);
        sale.unpause();
    }

    /*//////////////////////////////////////////////////////////////
                                SETTERS
    //////////////////////////////////////////////////////////////*/

    // Admin sets sale times
    function test_Admin_SetTimes() public {
        // Create fresh sale to be able to set times
        ATWOPublicSale impl = new ATWOPublicSale();
        bytes memory initData = abi.encodeCall(ATWOPublicSale.initialize, (address(atwo), admin));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        ATWOPublicSale s = ATWOPublicSale(address(proxy));

        vm.prank(admin);
        s.setTimes(uint64(block.timestamp + 10), uint64(block.timestamp + 100));
        
        assertEq(s.startTime(), uint64(block.timestamp + 10));
        assertEq(s.endTime(), uint64(block.timestamp + 100));
    }

    // SetTimes reverts when start time >= end time
    function test_SetTimes_Reverts_InvalidTimes() public {
        uint64 startTime = uint64(block.timestamp + 100);
        uint64 endTime = uint64(block.timestamp + 50); // end before start
        
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOPublicSale.InvalidTimes.selector, startTime, endTime));
        sale.setTimes(startTime, endTime);
    }

    // SetTimes reverts when sale is live
    function test_SetTimes_Reverts_SaleLive() public {
        // Sale is already live in base test setup
        assertTrue(sale.status() == IATWOPublicSale.ATWOSaleStatus.Live);
        
        vm.prank(admin);
        vm.expectRevert(IATWOPublicSale.SaleLive.selector);
        sale.setTimes(uint64(block.timestamp + 100), uint64(block.timestamp + 200));
    }

    // SetTimes reverts when sale has already started
    function test_SetTimes_Reverts_SaleAlreadyStarted() public {
        // Create fresh sale
        ATWOPublicSale impl = new ATWOPublicSale();
        bytes memory initData = abi.encodeCall(ATWOPublicSale.initialize, (address(atwo), admin));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        ATWOPublicSale s = ATWOPublicSale(address(proxy));

        // Set initial times
        vm.prank(admin);
        s.setTimes(uint64(block.timestamp + 10), uint64(block.timestamp + 100));

        // Warp to after end (sale ended)
        vm.warp(block.timestamp + 150);
        assertTrue(s.status() == IATWOPublicSale.ATWOSaleStatus.Ended);

        // Try to set times again - should fail because sale already started
        vm.prank(admin);
        vm.expectRevert(IATWOPublicSale.SaleAlreadyStarted.selector);
        s.setTimes(uint64(block.timestamp + 200), uint64(block.timestamp + 300));
    }

    // SetTimes succeeds when sale not started yet
    function test_SetTimes_Succeeds_BeforeStart() public {
        // Create fresh sale
        ATWOPublicSale impl = new ATWOPublicSale();
        bytes memory initData = abi.encodeCall(ATWOPublicSale.initialize, (address(atwo), admin));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        ATWOPublicSale s = ATWOPublicSale(address(proxy));

        // Set initial times
        vm.prank(admin);
        s.setTimes(uint64(block.timestamp + 10), uint64(block.timestamp + 100));

        // Should still be NotStarted
        assertTrue(s.status() == IATWOPublicSale.ATWOSaleStatus.NotStarted);

        // Update times before sale starts - should succeed
        vm.prank(admin);
        s.setTimes(uint64(block.timestamp + 20), uint64(block.timestamp + 200));

        assertEq(s.startTime(), uint64(block.timestamp + 20));
        assertEq(s.endTime(), uint64(block.timestamp + 200));
    }

    // Admin sets hard cap in ATWO
    function test_Admin_SetHardCapAtwo() public {
        vm.prank(admin);
        sale.setHardCapAtwo(123);
    }

    // Admin toggles allowed token
    function test_Admin_SetTokenAllowed_Toggle() public {
        vm.prank(admin);
        sale.setTokenAllowed(address(usdt), false);
        vm.prank(admin);
        sale.setTokenAllowed(address(usdt), true);
    }

    // Admin sets token price
    function test_Admin_SetTokenPrice() public {
        vm.prank(admin);
        sale.setTokenPrice(address(usdt), 2e18);
    }

    // Set token price reverts when token not allowed
    function test_SetTokenPrice_Reverts_TokenNotAllowed() public {
        vm.prank(admin);
        sale.setTokenAllowed(address(usdt), false);
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOPublicSale.TokenNotAllowed.selector, address(usdt)));
        sale.setTokenPrice(address(usdt), 1);
    }

    /*//////////////////////////////////////////////////////////////
                                TREASURY
    //////////////////////////////////////////////////////////////*/

    // Set treasury reverts when address is zero
    function test_SetTreasury_Reverts_ZeroAddress() public {
        vm.prank(admin);
        vm.expectRevert(IATWOPublicSale.ZeroAddress.selector);
        sale.setTreasury(address(0));
    }

    // Setting treasury works and funds are forwarded on buy (checked in Buy tests)
    function test_SetTreasury_Works() public {
        vm.prank(admin);
        sale.setTreasury(admin);
    }

    /*//////////////////////////////////////////////////////////////
                                  VIEWS
    //////////////////////////////////////////////////////////////*/

    // Status returns NotStarted, Live, then Ended over time
    function test_Status_Returns_NotStarted_Live_Ended() public {
        // fresh proxy to control start time
        ATWOPublicSale impl = new ATWOPublicSale();
        bytes memory initData = abi.encodeCall(ATWOPublicSale.initialize, (address(atwo), admin));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        ATWOPublicSale s = ATWOPublicSale(address(proxy));

        vm.prank(admin);
        s.setTimes(uint64(block.timestamp + 100), uint64(block.timestamp + 200));

        assertEq(uint8(s.status()), uint8(IATWOPublicSale.ATWOSaleStatus.NotStarted));

        vm.warp(block.timestamp + 150);
        assertEq(uint8(s.status()), uint8(IATWOPublicSale.ATWOSaleStatus.Live));

        vm.warp(block.timestamp + 250);
        assertEq(uint8(s.status()), uint8(IATWOPublicSale.ATWOSaleStatus.Ended));
    }

    /*//////////////////////////////////////////////////////////////
                               UUPS UPGRADE
    //////////////////////////////////////////////////////////////*/

    // Admin can seed ATWO inventory
    function test_Admin_CanSeed() public {
        vm.prank(admin);
        atwo.approve(address(sale), type(uint256).max);
        vm.prank(admin);
        sale.seed(1e18);
    }

    /*//////////////////////////////////////////////////////////////
                              RECOVER
    //////////////////////////////////////////////////////////////*/

    // Recover reverts when grace period has not passed
    function test_Recover_Reverts_GracePeriodNotPassed() public {
        // Seed contract with additional ATWO
        uint256 seedAmount = 1_000e18;
        vm.startPrank(admin);
        atwo.approve(address(sale), type(uint256).max);
        sale.seed(seedAmount);
        vm.stopPrank();

        address recipient = makeAddr("recipient");
        uint256 recoverAmount = 500e18;
        
        uint64 deploymentTime = sale.deploymentTime();
        uint64 gracePeriodEnd = deploymentTime + sale.GRACE_PERIOD_DURATION();
        uint64 currentTime = uint64(block.timestamp);
        
        // Try to recover before grace period ends
        vm.prank(admin);
        vm.expectRevert(
            abi.encodeWithSelector(
                IATWOPublicSale.GracePeriodNotPassed.selector,
                currentTime,
                deploymentTime,
                gracePeriodEnd
            )
        );
        sale.recover(address(atwo), recipient, recoverAmount);
    }

    // Recover succeeds after grace period has passed (365 days)
    function test_Recover_Succeeds_AfterGracePeriod() public {
        // Seed contract with additional ATWO
        uint256 seedAmount = 1_000e18;
        vm.startPrank(admin);
        atwo.approve(address(sale), type(uint256).max);
        sale.seed(seedAmount);
        vm.stopPrank();

        address recipient = makeAddr("recipient");
        uint256 recoverAmount = 500e18;
        uint256 before = atwo.balanceOf(recipient);

        // Warp past grace period (365 days)
        uint64 deploymentTime = sale.deploymentTime();
        vm.warp(deploymentTime + sale.GRACE_PERIOD_DURATION());

        vm.prank(admin);
        sale.recover(address(atwo), recipient, recoverAmount);

        uint256 afterBal = atwo.balanceOf(recipient);
        assertEq(afterBal - before, recoverAmount);
    }

    // Recover reverts when recipient is zero address
    function test_Recover_Reverts_ZeroAddress() public {
        // Warp past grace period first
        uint64 deploymentTime = sale.deploymentTime();
        vm.warp(deploymentTime + sale.GRACE_PERIOD_DURATION());

        vm.prank(admin);
        vm.expectRevert(IATWOPublicSale.ZeroAddress.selector);
        sale.recover(address(atwo), address(0), 100e18);
    }

    // Recover transfers ATWO tokens from contract to recipient
    function test_Recover_Succeeds_TransfersATWO() public {
        // Seed contract with additional ATWO
        uint256 seedAmount = 1_000e18;
        vm.startPrank(admin);
        atwo.approve(address(sale), type(uint256).max);
        sale.seed(seedAmount);
        vm.stopPrank();

        address recipient = makeAddr("recipient");
        uint256 recoverAmount = 500e18;
        uint256 before = atwo.balanceOf(recipient);

        // Warp past grace period
        uint64 deploymentTime = sale.deploymentTime();
        vm.warp(deploymentTime + sale.GRACE_PERIOD_DURATION());

        vm.prank(admin);
        sale.recover(address(atwo), recipient, recoverAmount);

        uint256 afterBal = atwo.balanceOf(recipient);
        assertEq(afterBal - before, recoverAmount);
    }

    // Recover transfers other tokens (e.g., USDT) from contract to recipient
    function test_Recover_Succeeds_TransfersOtherToken() public {
        // Transfer some USDT to the contract
        uint256 usdtAmount = 1_000e18;
        vm.prank(user);
        usdt.transfer(address(sale), usdtAmount);

        address recipient = makeAddr("recipient");
        uint256 recoverAmount = 500e18;
        uint256 before = usdt.balanceOf(recipient);

        // Warp past grace period
        uint64 deploymentTime = sale.deploymentTime();
        vm.warp(deploymentTime + sale.GRACE_PERIOD_DURATION());

        vm.prank(admin);
        sale.recover(address(usdt), recipient, recoverAmount);

        uint256 afterBal = usdt.balanceOf(recipient);
        assertEq(afterBal - before, recoverAmount);
    }

    // Recover reverts when caller is not admin
    function test_Recover_Reverts_NotAdmin() public {
        address recipient = makeAddr("recipient");
        bytes32 adminRole = sale.ADMIN_ROLE();
        
        // Warp past grace period
        uint64 deploymentTime = sale.deploymentTime();
        vm.warp(deploymentTime + sale.GRACE_PERIOD_DURATION());
        
        vm.prank(user);
        vm.expectRevert(
            abi.encodeWithSelector(
                AccessControlUnauthorizedAccount.selector,
                user,
                adminRole
            )
        );
        sale.recover(address(atwo), recipient, 1e18);
    }

    // Recover can transfer full balance
    function test_Recover_Succeeds_FullBalance() public {
        // Seed contract with ATWO
        uint256 seedAmount = 1_000e18;
        vm.startPrank(admin);
        atwo.approve(address(sale), type(uint256).max);
        sale.seed(seedAmount);
        vm.stopPrank();

        address recipient = makeAddr("recipient");
        uint256 contractBalance = atwo.balanceOf(address(sale));
        uint256 before = atwo.balanceOf(recipient);

        // Warp past grace period
        uint64 deploymentTime = sale.deploymentTime();
        vm.warp(deploymentTime + sale.GRACE_PERIOD_DURATION());

        vm.prank(admin);
        sale.recover(address(atwo), recipient, contractBalance);

        uint256 afterBal = atwo.balanceOf(recipient);
        assertEq(afterBal - before, contractBalance);
        assertEq(atwo.balanceOf(address(sale)), 0);
    }

    // Recover can recover leftover payment tokens
    function test_Recover_Succeeds_RecoverPaymentTokens() public {
        // Simulate some payment tokens stuck in contract (e.g., from failed transfers)
        uint256 stuckAmount = 100e18;
        vm.prank(user);
        usdt.transfer(address(sale), stuckAmount);

        address recipient = makeAddr("recipient");
        uint256 before = usdt.balanceOf(recipient);

        // Warp past grace period
        uint64 deploymentTime = sale.deploymentTime();
        vm.warp(deploymentTime + sale.GRACE_PERIOD_DURATION());

        vm.prank(admin);
        sale.recover(address(usdt), recipient, stuckAmount);

        uint256 afterBal = usdt.balanceOf(recipient);
        assertEq(afterBal - before, stuckAmount);
    }

    // UUPS upgrade works and exposes new method
    function test_UUPS_Upgrade_Works() public {
        // Upgrade via admin
        ATWOPublicSaleV2 newImpl = new ATWOPublicSaleV2();
        vm.prank(admin);
        IUUPSUpgradableCaller(address(sale)).upgradeToAndCall(address(newImpl), "");
        // sanity: call new method
        assertEq(ATWOPublicSaleV2(address(sale)).version(), 2);
    }

    /*//////////////////////////////////////////////////////////////
                           UPGRADE TIMELOCK
    //////////////////////////////////////////////////////////////*/

    // First upgrade succeeds immediately (no previous upgrade)
    function test_Upgrade_Succeeds_FirstUpgradeImmediately() public {
        ATWOPublicSaleV2 newImpl = new ATWOPublicSaleV2();
        
        // Verify lastUpgradeTime is 0 initially
        assertEq(sale.lastUpgradeTime(), 0);
        
        vm.prank(admin);
        IUUPSUpgradableCaller(address(sale)).upgradeToAndCall(address(newImpl), "");
        
        // Verify upgrade succeeded
        uint256 v = ATWOPublicSaleV2(address(sale)).version();
        assertEq(v, 2);
        
        // Verify lastUpgradeTime was updated
        assertEq(sale.lastUpgradeTime(), block.timestamp);
    }

    // Second upgrade reverts if timelock delay has not passed
    function test_Upgrade_Reverts_TimelockNotPassed() public {
        ATWOPublicSaleV2 newImpl1 = new ATWOPublicSaleV2();
        ATWOPublicSaleV2 newImpl2 = new ATWOPublicSaleV2();
        
        uint64 delay = sale.upgradeTimelockDelay();
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(sale)).upgradeToAndCall(address(newImpl1), "");
        
        // Get the actual lastUpgradeTime after first upgrade
        uint64 lastUpgradeTime = sale.lastUpgradeTime();
        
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
        IUUPSUpgradableCaller(address(sale)).upgradeToAndCall(address(newImpl2), "");
    }

    // Second upgrade succeeds after timelock delay has passed
    function test_Upgrade_Succeeds_AfterTimelockDelay() public {
        ATWOPublicSaleV2 newImpl1 = new ATWOPublicSaleV2();
        ATWOPublicSaleV2 newImpl2 = new ATWOPublicSaleV2();
        
        uint64 initialTime = uint64(block.timestamp);
        uint64 delay = sale.upgradeTimelockDelay();
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(sale)).upgradeToAndCall(address(newImpl1), "");
        
        // Warp to exactly when delay has passed
        vm.warp(initialTime + delay);
        
        // Second upgrade should succeed
        vm.prank(admin);
        IUUPSUpgradableCaller(address(sale)).upgradeToAndCall(address(newImpl2), "");
        
        // Verify upgrade succeeded
        uint256 v = ATWOPublicSaleV2(address(sale)).version();
        assertEq(v, 2);
        
        // Verify lastUpgradeTime was updated
        assertEq(sale.lastUpgradeTime(), initialTime + delay);
    }

    // Admin can set upgrade timelock delay
    function test_SetUpgradeTimelockDelay_Succeeds() public {
        uint64 newDelay = 14 days;
        
        vm.prank(admin);
        sale.setUpgradeTimelockDelay(newDelay);
        
        assertEq(sale.upgradeTimelockDelay(), newDelay);
    }

    // Set upgrade timelock delay reverts when not admin
    function test_SetUpgradeTimelockDelay_Reverts_NotAdmin() public {
        bytes32 adminRole = sale.ADMIN_ROLE();
        
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, adminRole));
        sale.setUpgradeTimelockDelay(14 days);
    }

    // Upgrade succeeds when timelock delay is reduced to a value that has already passed
    function test_Upgrade_Succeeds_WhenDelayReducedToPassedValue() public {
        ATWOPublicSaleV2 newImpl1 = new ATWOPublicSaleV2();
        ATWOPublicSaleV2 newImpl2 = new ATWOPublicSaleV2();
        
        uint64 initialDelay = sale.upgradeTimelockDelay(); // 1 day
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(sale)).upgradeToAndCall(address(newImpl1), "");
        
        uint64 lastUpgradeTime = sale.lastUpgradeTime();
        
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
        IUUPSUpgradableCaller(address(sale)).upgradeToAndCall(address(newImpl2), "");
        
        // Reduce delay to 6 hours (which has already passed - 12 hours > 6 hours)
        uint64 newDelay = 6 hours;
        vm.prank(admin);
        sale.setUpgradeTimelockDelay(newDelay);
        
        // Now upgrade should succeed because 12 hours >= 6 hours
        vm.prank(admin);
        IUUPSUpgradableCaller(address(sale)).upgradeToAndCall(address(newImpl2), "");
        
        uint256 v = ATWOPublicSaleV2(address(sale)).version();
        assertEq(v, 2);
        
        // Verify lastUpgradeTime was updated
        assertEq(sale.lastUpgradeTime(), lastUpgradeTime + 12 hours);
    }
}

