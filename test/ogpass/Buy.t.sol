// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {OGPassBaseTest, StableMock} from "./helpers/OGPassBase.t.sol";
import {IOGPassSale} from "../../src/interfaces/IOGPassSale.sol";

contract OGPassBuyTest is OGPassBaseTest {
    function test_Buy_Reverts_NotOpenForType_ProPhase() public {
        vm.startPrank(user);
        StableMock(usdt).approve(address(sale), type(uint256).max);
        vm.expectRevert(abi.encodeWithSelector(IOGPassSale.NotOpenForType.selector, IOGPassSale.PassType.Pro));
        sale.buy(address(usdt), IOGPassSale.PassType.Pro);
        vm.stopPrank();
    }

    function test_Buy_Reverts_TokenNotAllowed() public {
        address other = address(0xdeadbeef);
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(IOGPassSale.TokenNotAllowed.selector, other));
        sale.buy(other, IOGPassSale.PassType.Champion);
    }

    function test_Buy_Succeeds_Champion_Then_Open_Others() public {
        // Champion purchase
        vm.startPrank(user);
        StableMock(usdt).approve(address(sale), type(uint256).max);
        sale.buy(address(usdt), IOGPassSale.PassType.Champion);
        vm.stopPrank();
        assertEq(nft.balanceOf(user), 1);
        assertEq(sale.remaining(IOGPassSale.PassType.Champion), 9);

        // Open other types and purchase Pro and Rookie
        vm.startPrank(admin);
        sale.setSaleOpen(IOGPassSale.PassType.Pro, true);
        sale.setSaleOpen(IOGPassSale.PassType.Rookie, true);
        vm.stopPrank();

        vm.startPrank(user);
        sale.buy(address(usdt), IOGPassSale.PassType.Pro);
        sale.buy(address(usdt), IOGPassSale.PassType.Rookie);
        vm.stopPrank();

        assertEq(nft.balanceOf(user), 3);
    }

    function test_Buy_Reverts_SoldOut() public {
        // Set supply 1 and buy twice
        vm.prank(admin);
        sale.setSupply(IOGPassSale.PassType.Champion, 1);

        vm.startPrank(user);
        StableMock(usdt).approve(address(sale), type(uint256).max);
        sale.buy(address(usdt), IOGPassSale.PassType.Champion);
        vm.expectRevert(abi.encodeWithSelector(IOGPassSale.SoldOut.selector, IOGPassSale.PassType.Champion));
        sale.buy(address(usdt), IOGPassSale.PassType.Champion);
        vm.stopPrank();
    }
}
