// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ATWOOGPassBaseTest} from "./helpers/ATWOOGPassBase.t.sol";
import {IATWOOGPassSale} from "../../../src/interfaces/IATWOOGPassSale.sol";

contract OGPassBuyTest is ATWOOGPassBaseTest {

    /*//////////////////////////////////////////////////////////////
                                 NEGATIVE
    //////////////////////////////////////////////////////////////*/

    // Buy reverts when Pro phase not started
    function test_Buy_Reverts_NotOpenForType_ProPhase() public {
        vm.startPrank(user);
        usdt.approve(address(sale), type(uint256).max);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassSale.NotOpenForType.selector, IATWOOGPassSale.PassType.Pro));
        sale.buy(address(usdt), IATWOOGPassSale.PassType.Pro);
        vm.stopPrank();
    }

    // Buy reverts when token not allowed
    function test_Buy_Reverts_TokenNotAllowed() public {
        address other = address(0xdeadbeef);
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassSale.TokenNotAllowed.selector, other));
        sale.buy(other, IATWOOGPassSale.PassType.Champion);
    }

    // Buy reverts when selected type sold out
    function test_Buy_Reverts_SoldOut() public {
        // Set supply 1 and buy twice
        vm.prank(admin);
        sale.setSupply(IATWOOGPassSale.PassType.Champion, 1);

        vm.startPrank(user);
        usdt.approve(address(sale), type(uint256).max);
        sale.buy(address(usdt), IATWOOGPassSale.PassType.Champion);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassSale.SoldOut.selector, IATWOOGPassSale.PassType.Champion));
        sale.buy(address(usdt), IATWOOGPassSale.PassType.Champion);
        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                                 POSITIVE
    //////////////////////////////////////////////////////////////*/

    // Buy succeeds for Champion, then Pro/Rookie after opening
    function test_Buy_Succeeds_Champion_Then_Open_Others() public {
        // Champion purchase
        vm.startPrank(user);
        usdt.approve(address(sale), type(uint256).max);
        sale.buy(address(usdt), IATWOOGPassSale.PassType.Champion);
        vm.stopPrank();
        assertEq(sale.remainingSupplyOf(IATWOOGPassSale.PassType.Champion), 9);
        assertEq(simplePass.balanceOf(user), 1);

        // Open other types by setting start time and purchase Pro and Rookie
        vm.startPrank(admin);
        sale.setStartTime(IATWOOGPassSale.PassType.Pro, uint64(block.timestamp));
        sale.setStartTime(IATWOOGPassSale.PassType.Rookie, uint64(block.timestamp));
        vm.stopPrank();

        vm.startPrank(user);
        sale.buy(address(usdt), IATWOOGPassSale.PassType.Pro);
        sale.buy(address(usdt), IATWOOGPassSale.PassType.Rookie);
        vm.stopPrank();
        assertEq(rarityPassA.balanceOf(user), 1);
        assertEq(rarityPassB.balanceOf(user), 1);
        assertEq(simplePass.balanceOf(user), 1);
    }
}
