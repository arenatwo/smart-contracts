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

    function test_Initialize_Reverts_ZeroAddress() public {
        ATWOPublicSale impl = new ATWOPublicSale();
        bytes memory initData = abi.encodeCall(ATWOPublicSale.initialize, (address(0), address(0xBEEF)));
        vm.expectRevert(IATWOPublicSale.ZeroAddress.selector);
        new ERC1967Proxy(address(impl), initData);
    }

    /*//////////////////////////////////////////////////////////////
                               PAUSABLE
    //////////////////////////////////////////////////////////////*/

    function test_Admin_CanPauseUnpause() public {
        vm.prank(admin);
        sale.pause();
        vm.prank(admin);
        sale.unpause();
    }

    /*//////////////////////////////////////////////////////////////
                                SETTERS
    //////////////////////////////////////////////////////////////*/

    function test_Admin_SetStartTime() public {
        vm.prank(admin);
        sale.setStartTime(uint64(block.timestamp + 10));
    }

    function test_Admin_SetHardCapAtwo() public {
        vm.prank(admin);
        sale.setHardCapAtwo(123);
    }

    function test_Admin_SetTokenAllowed_Toggle() public {
        vm.prank(admin);
        sale.setTokenAllowed(address(usdt), false);
        vm.prank(admin);
        sale.setTokenAllowed(address(usdt), true);
    }

    function test_Admin_SetTokenPrice() public {
        vm.prank(admin);
        sale.setTokenPrice(address(usdt), 2e18);
    }

    function test_SetTokenPrice_Reverts_TokenNotAllowed() public {
        vm.prank(admin);
        sale.setTokenAllowed(address(usdt), false);
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOPublicSale.TokenNotAllowed.selector, address(usdt)));
        sale.setTokenPrice(address(usdt), 1);
    }

    /*//////////////////////////////////////////////////////////////
                               UUPS UPGRADE
    //////////////////////////////////////////////////////////////*/

    function test_Admin_CanSeedAndRecover() public {
        vm.prank(admin);
        atwo.approve(address(sale), type(uint256).max);
        vm.prank(admin);
        sale.seed(1e18);

        vm.prank(admin);
        sale.recover(address(atwo), admin, 1e18);
    }

    function test_UUPS_Upgrade_Works() public {
        // Upgrade via admin
        ATWOPublicSaleV2 newImpl = new ATWOPublicSaleV2();
        vm.prank(admin);
        IUUPSUpgradableCaller(address(sale)).upgradeToAndCall(address(newImpl), "");
        // sanity: call new method
        assertEq(ATWOPublicSaleV2(address(sale)).version(), 2);
    }

    /*//////////////////////////////////////////////////////////////
                                 RECOVER
    //////////////////////////////////////////////////////////////*/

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
}

