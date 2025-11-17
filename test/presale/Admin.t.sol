// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ATWOPresaleBaseTest, ATWOPresaleV2, IUUPSUpgradableCaller} from "./helpers/ATWOPresaleBase.t.sol";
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
        // Move out of live window
        vm.warp(block.timestamp - 2);
        vm.prank(admin);
        presale.setTimes(uint64(block.timestamp + 100), uint64(block.timestamp + 200));
        vm.prank(admin);
        presale.setHardCapAtwo(123e18);
        vm.prank(admin);
        presale.setTokenAllowed(address(0xBEEF), true);
        vm.prank(admin);
        presale.setTokenPrice(address(0xBEEF), 42);
        vm.prank(admin);
        presale.setTreasury(address(0xCAFE));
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

}


