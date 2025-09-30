// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ATWOPublicSaleBaseTest} from "./helpers/ATWOPublicSaleBase.t.sol";
import {IATWOPublicSale} from "../../src/interfaces/IATWOPublicSale.sol";

contract ATWOPublicSaleBuyTest is ATWOPublicSaleBaseTest {

    /*//////////////////////////////////////////////////////////////
                                 NEGATIVE
    //////////////////////////////////////////////////////////////*/

    function test_Revert_BeforeStart() public {
        // Warp to just before configured start time
        uint64 st = sale.startTime();
        vm.warp(uint256(st) - 1);
        vm.expectRevert(IATWOPublicSale.SaleNotStarted.selector);
        sale.buyToken(address(usdt), 1);
    }

    function test_Revert_TokenNotAllowed() public {
        // Disable allowed token and try to use it
        vm.prank(admin);
        sale.setTokenAllowed(address(usdt), false);
        vm.expectRevert(abi.encodeWithSelector(IATWOPublicSale.TokenNotAllowed.selector, address(usdt)));
        sale.buyToken(address(usdt), 1);
    }

    function test_Revert_AmountZero() public {
        vm.expectRevert(IATWOPublicSale.AmountZero.selector);
        sale.buyToken(address(usdt), 0);
    }

    function test_Revert_PriceZero() public {
        vm.prank(admin);
        sale.setTokenAllowed(address(usdt), true);
        vm.prank(admin);
        sale.setTokenPrice(address(usdt), 0);
        vm.expectRevert(abi.encodeWithSelector(IATWOPublicSale.PriceZero.selector, address(usdt)));
        sale.buyToken(address(usdt), 1);
    }

    function test_Revert_TooSmallPurchase() public {
        vm.prank(admin);
        sale.setTokenPrice(address(usdt), type(uint256).max);
        vm.expectRevert(IATWOPublicSale.TooSmallPurchase.selector);
        sale.buyToken(address(usdt), 1);
    }

    function test_Revert_HardCapExceeded() public {
        vm.prank(admin);
        sale.setHardCapAtwo(50e18);
        vm.startPrank(user);
        usdt.approve(address(sale), type(uint256).max);
        vm.expectRevert(abi.encodeWithSelector(IATWOPublicSale.HardCapExceeded.selector, 100e18, 50e18));
        sale.buyToken(address(usdt), 100e18);
        vm.stopPrank();
    }

    function test_Revert_InsufficientAtwoBalance() public {
        // Drain sale ATWO
        vm.prank(admin);
        sale.recover(address(atwo), admin, 500_000e18);
        vm.startPrank(user);
        usdt.approve(address(sale), type(uint256).max);
        vm.expectRevert(abi.encodeWithSelector(IATWOPublicSale.InsufficientAtwoBalance.selector, 100e18, 0));
        sale.buyToken(address(usdt), 100e18);
        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                                 POSITIVE
    //////////////////////////////////////////////////////////////*/

    function test_Buy_Succeeds_TransfersATWOAndStoresAccounting() public {
        uint256 payAmount = 100e18; // 100 USDT -> 100 ATWO
        vm.startPrank(user);
        usdt.approve(address(sale), type(uint256).max);
        sale.buyToken(address(usdt), payAmount);
        vm.stopPrank();

        assertEq(atwo.balanceOf(user), payAmount, "user received ATWO");
        assertEq(sale.purchasedAtwo(user), payAmount, "accounting updated");
    }
}

