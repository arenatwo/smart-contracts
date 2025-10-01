// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ATWOPublicSaleBaseTest, ATWOPublicSaleV2, IUUPSUpgradableCaller} from "./helpers/ATWOPublicSaleBase.t.sol";
import {IATWOPublicSale} from "../../src/interfaces/IATWOPublicSale.sol";
import {ATWOPublicSale} from "../../src/contracts/ATWOPublicSale.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract ATWOPublicSaleAdminTest is ATWOPublicSaleBaseTest {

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

    // Admin sets sale start time
    function test_Admin_SetStartTime() public {
        vm.prank(admin);
        sale.setStartTime(uint64(block.timestamp + 10));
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
                                 RECOVER
    //////////////////////////////////////////////////////////////*/

    // Recover transfers payment token to recipient
    function test_Recover_NonAtwo_TransfersPaymentToken() public {
        // user buys so sale holds USDT
        vm.startPrank(user);
        usdt.approve(address(sale), type(uint256).max);
        sale.buyToken(address(usdt), 50e18);
        vm.stopPrank();

        uint256 beforeContract = usdt.balanceOf(address(sale));
        uint256 beforeAdmin = usdt.balanceOf(admin);

        vm.prank(admin);
        sale.recover(address(usdt), admin, 20e18);

        assertEq(usdt.balanceOf(address(sale)), beforeContract - 20e18);
        assertEq(usdt.balanceOf(admin), beforeAdmin + 20e18);
    }

    /*//////////////////////////////////////////////////////////////
                                  VIEWS
    //////////////////////////////////////////////////////////////*/

    // Status returns NotStarted then Live over time
    function test_Status_Returns_NotStarted_Live() public {
        // fresh proxy to control start time
        ATWOPublicSale impl = new ATWOPublicSale();
        bytes memory initData = abi.encodeCall(ATWOPublicSale.initialize, (address(atwo), admin));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        ATWOPublicSale s = ATWOPublicSale(address(proxy));

        vm.prank(admin);
        s.setStartTime(uint64(block.timestamp + 100));

        assertEq(uint8(s.status()), uint8(IATWOPublicSale.ATWOSaleStatus.NotStarted));

        vm.warp(block.timestamp + 150);
        assertEq(uint8(s.status()), uint8(IATWOPublicSale.ATWOSaleStatus.Live));
    }

    /*//////////////////////////////////////////////////////////////
                               UUPS UPGRADE
    //////////////////////////////////////////////////////////////*/

    // Admin can seed and then recover ATWO
    function test_Admin_CanSeedAndRecover() public {
        vm.prank(admin);
        atwo.approve(address(sale), type(uint256).max);
        vm.prank(admin);
        sale.seed(1e18);

        vm.prank(admin);
        sale.recover(address(atwo), admin, 1e18);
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
}

