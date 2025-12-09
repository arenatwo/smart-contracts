// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {ATWOPublicSaleBaseTest} from "./helpers/ATWOPublicSaleBase.t.sol";
import {IATWOPublicSale} from "../../src/interfaces/IATWOPublicSale.sol";
import {ATWOPublicSale} from "../../src/contracts/ATWOPublicSale.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract ATWOPublicSaleBuyTest is ATWOPublicSaleBaseTest {

    /*//////////////////////////////////////////////////////////////
                                 NEGATIVE
    //////////////////////////////////////////////////////////////*/

    // Buy reverts if treasury is not set
    function test_Revert_TreasuryNotSet() public {
        // Create a fresh sale contract without treasury
        ATWOPublicSale impl = new ATWOPublicSale();
        bytes memory initData = abi.encodeCall(ATWOPublicSale.initialize, (address(atwo), admin));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        ATWOPublicSale freshSale = ATWOPublicSale(address(proxy));
        
        // Configure sale but don't set treasury
        vm.startPrank(admin);
        freshSale.setTimes(uint64(block.timestamp), uint64(block.timestamp + 1000));
        freshSale.setTokenAllowed(address(usdt), true);
        freshSale.setTokenPrice(address(usdt), 1e18);
        atwo.approve(address(freshSale), type(uint256).max);
        freshSale.seed(1000e18);
        vm.stopPrank();
        
        // Try to buy without treasury set
        vm.startPrank(user);
        usdt.approve(address(freshSale), type(uint256).max);
        vm.expectRevert(IATWOPublicSale.TreasuryNotSet.selector);
        freshSale.buyToken(address(usdt), 100e18);
        vm.stopPrank();
    }

    // Buy reverts if sale not started
    function test_Revert_BeforeStart() public {
        // Warp to just before configured start time
        uint64 st = sale.startTime();
        vm.warp(uint256(st) - 1);
        vm.expectRevert(IATWOPublicSale.SaleNotLive.selector);
        sale.buyToken(address(usdt), 1);
    }

    // Buy reverts if sale has ended
    function test_Revert_AfterEnd() public {
        // Warp to after configured end time
        uint64 et = sale.endTime();
        vm.warp(uint256(et) + 1);
        vm.expectRevert(IATWOPublicSale.SaleNotLive.selector);
        sale.buyToken(address(usdt), 1);
    }

    // Buy reverts if token is not allowed
    function test_Revert_TokenNotAllowed() public {
        // Disable allowed token and try to use it
        vm.prank(admin);
        sale.setTokenAllowed(address(usdt), false);
        vm.expectRevert(abi.encodeWithSelector(IATWOPublicSale.TokenNotAllowed.selector, address(usdt)));
        sale.buyToken(address(usdt), 1);
    }

    // Buy reverts if amount is zero
    function test_Revert_AmountZero() public {
        vm.expectRevert(IATWOPublicSale.AmountZero.selector);
        sale.buyToken(address(usdt), 0);
    }

    // Buy reverts if price is zero
    function test_Revert_PriceZero() public {
        vm.prank(admin);
        sale.setTokenAllowed(address(usdt), true);
        vm.prank(admin);
        sale.setTokenPrice(address(usdt), 0);
        vm.expectRevert(abi.encodeWithSelector(IATWOPublicSale.PriceZero.selector, address(usdt)));
        sale.buyToken(address(usdt), 1);
    }

    // Buy reverts if purchase too small
    function test_Revert_TooSmallPurchase() public {
        vm.prank(admin);
        sale.setTokenPrice(address(usdt), type(uint256).max);
        vm.expectRevert(IATWOPublicSale.TooSmallPurchase.selector);
        sale.buyToken(address(usdt), 1);
    }

    // Buy reverts if hard cap exceeded
    function test_Revert_HardCapExceeded() public {
        vm.prank(admin);
        sale.setHardCapAtwo(50e18);
        vm.startPrank(user);
        usdt.approve(address(sale), type(uint256).max);
        vm.expectRevert(abi.encodeWithSelector(IATWOPublicSale.HardCapExceeded.selector, 100e18, 50e18));
        sale.buyToken(address(usdt), 100e18);
        vm.stopPrank();
    }

    // Buy reverts if insufficient ATWO balance in contract
    function test_Revert_InsufficientAtwoBalance() public {
        // Attempt to buy more ATWO than available inventory (seeded 500_000e18 in setup)
        uint256 payAmount = 600_000e18; // 600k USDT -> 600k ATWO requested
        vm.startPrank(user);
        usdt.approve(address(sale), type(uint256).max);
        vm.expectRevert(abi.encodeWithSelector(IATWOPublicSale.InsufficientAtwoBalance.selector, payAmount, 500_000e18));
        sale.buyToken(address(usdt), payAmount);
        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                                 POSITIVE
    //////////////////////////////////////////////////////////////*/

    // Buy succeeds and updates accounting
    function test_Buy_Succeeds_TransfersATWOAndStoresAccounting() public {
        uint256 payAmount = 100e18; // 100 USDT -> 100 ATWO
        vm.startPrank(user);
        usdt.approve(address(sale), type(uint256).max);
        sale.buyToken(address(usdt), payAmount);
        vm.stopPrank();

        assertEq(atwo.balanceOf(user), payAmount, "user received ATWO");
        assertEq(sale.purchasedAtwo(user), payAmount, "accounting updated");
    }

    // Buy forwards funds to treasury
    function test_Buy_ForwardsFundsToTreasury() public {
        uint256 payAmount = 100e18;
        uint256 beforeTreasury = usdt.balanceOf(treasury);
        vm.startPrank(user);
        usdt.approve(address(sale), type(uint256).max);
        sale.buyToken(address(usdt), payAmount);
        vm.stopPrank();
        assertEq(usdt.balanceOf(treasury), beforeTreasury + payAmount);
    }
}

