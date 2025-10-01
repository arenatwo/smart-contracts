// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ATWOPresaleBaseTest} from "./helpers/ATWOPresaleBase.t.sol";
import {IATWOPresale} from "../../src/interfaces/IATWOPresale.sol";
import {StableCoinMock} from "../../script/mocks/StableCoinMock.sol";

contract ATWOPresaleContributeTokens is ATWOPresaleBaseTest {
    
    /*//////////////////////////////////////////////////////////////
                             NEGATIVE TESTS
    //////////////////////////////////////////////////////////////*/
    
    // Contribute reverts when sale is not live
    function test_ContributeTokens_Revert_WhenNotLive() public {
        vm.warp(block.timestamp + 8 days);
        vm.prank(user);
        vm.expectRevert(IATWOPresale.SaleNotLive.selector);
        presale.contributeToken(address(usdt), 1);
    }

    // Contribute reverts when token is not allowed
    function test_ContributeTokens_Revert_TokenNotAllowed() public {
        StableCoinMock other = new StableCoinMock("Other", "OTH", address(this));
        other.mint(user, 100e18);
        vm.startPrank(user);
        other.approve(address(presale), 10e18);
        vm.expectRevert(abi.encodeWithSelector(IATWOPresale.TokenNotAllowed.selector, address(other)));
        presale.contributeToken(address(other), 10e18);
        vm.stopPrank();
    }

    // Contribute reverts when amount is zero
    function test_ContributeTokens_Revert_AmountZero() public {
        vm.prank(user);
        vm.expectRevert(IATWOPresale.AmountZero.selector);
        presale.contributeToken(address(usdt), 0);
    }

    // Contribute reverts when price is zero
    function test_ContributeTokens_Revert_PriceZero() public {
        StableCoinMock other = new StableCoinMock("Other2", "OTH2", address(this));
        // allow token but do not set price
        vm.prank(admin);
        presale.setTokenAllowed(address(other), true);
        other.mint(user, 1e18);
        vm.startPrank(user);
        other.approve(address(presale), 1e18);
        vm.expectRevert(abi.encodeWithSelector(IATWOPresale.PriceZero.selector, address(other)));
        presale.contributeToken(address(other), 1e18);
        vm.stopPrank();
    }

    // Contribute reverts when purchase too small
    function test_ContributeTokens_Revert_TooSmallPurchase() public {
        // Set price very high for usdt so amount produces 0 purchased
        vm.prank(admin);
        presale.setTokenPrice(address(usdt), 2e18);
        vm.startPrank(user);
        usdt.approve(address(presale), 1);
        vm.expectRevert(IATWOPresale.TooSmallPurchase.selector);
        presale.contributeToken(address(usdt), 1);
        vm.stopPrank();
    }

    // Contribute reverts when hard cap exceeded
    function test_ContributeTokens_Revert_HardCapExceeded() public {
        // Set hard cap to 100 ATWO and try purchasing 200 ATWO
        vm.startPrank(admin);
        presale.setHardCapAtwo(100e18);
        presale.setTokenPrice(address(usdt), 1e18); // 1:1
        vm.stopPrank();
        usdt.mint(user, 200e18);
        vm.startPrank(user);
        usdt.approve(address(presale), 200e18);
        vm.expectRevert(abi.encodeWithSelector(IATWOPresale.HardCapExceeded.selector, 200e18, 100e18));
        presale.contributeToken(address(usdt), 200e18);
        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                             POSITIVE TESTS
    //////////////////////////////////////////////////////////////*/

    // Contribute succeeds and updates accounting
    function test_ContributeTokens_Succeeds() public {
        uint256 amount = 100e18;
        vm.startPrank(user);
        usdt.approve(address(presale), amount);
        presale.contributeToken(address(usdt), amount);
        vm.stopPrank();
        assertEq(presale.purchasedAtwo(user), amount);
    }

    // Contribute forwards funds to treasury when set
    function test_ContributeTokens_Succeeds_ForwardsToTreasury() public {
        uint256 amount = 50e18;
        uint256 beforeTreasury = usdt.balanceOf(treasury);
        vm.startPrank(user);
        usdt.approve(address(presale), amount);
        presale.contributeToken(address(usdt), amount);
        vm.stopPrank();
        uint256 afterTreasury = usdt.balanceOf(treasury);
        assertEq(afterTreasury - beforeTreasury, amount);
    }

    // Contribute holds funds in contract when treasury unset
    function test_ContributeTokens_Succeeds_HoldsInContract_WhenTreasuryUnset() public {
        // Unset treasury so funds stay in contract
        vm.prank(admin);
        presale.setTreasury(address(0));

        uint256 amount = 25e18;
        uint256 beforeContract = usdt.balanceOf(address(presale));
        vm.startPrank(user);
        usdt.approve(address(presale), amount);
        presale.contributeToken(address(usdt), amount);
        vm.stopPrank();
        uint256 afterContract = usdt.balanceOf(address(presale));
        assertEq(afterContract - beforeContract, amount);
    }

}


