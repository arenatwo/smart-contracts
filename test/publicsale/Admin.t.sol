// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {ATWOPublicSaleBaseTest, ATWOPublicSaleV2, IUUPSUpgradableCaller} from "./helpers/ATWOPublicSaleBase.t.sol";
import {IATWOPublicSale} from "../../src/interfaces/IATWOPublicSale.sol";
import {ATWOPublicSale} from "../../src/contracts/ATWOPublicSale.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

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

        vm.prank(admin);
        sale.recover(address(usdt), recipient, recoverAmount);

        uint256 afterBal = usdt.balanceOf(recipient);
        assertEq(afterBal - before, recoverAmount);
    }

    // Recover reverts when caller is not admin
    function test_Recover_Reverts_NotAdmin() public {
        address recipient = makeAddr("recipient");
        bytes32 adminRole = sale.ADMIN_ROLE();
        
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
}

