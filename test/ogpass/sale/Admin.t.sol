// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ATWOOGPassBaseTest} from "./helpers/ATWOOGPassBase.t.sol";
import {IATWOOGPassSale} from "../../../src/interfaces/IATWOOGPassSale.sol";
import {ATWOOGPassSale} from "../../../src/contracts/ATWOOGPassSale.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {MockERC20} from "../../mocks/MockERC20.sol";
import {ATWOOGPassSaleV2, IUUPSUpgradableCaller} from "./helpers/ATWOOGPassBase.t.sol";

contract ATWOOGPassSaleAdminTest is ATWOOGPassBaseTest {

    // Mirror OZ AccessControl custom error for precise revert matching (account, role)
    error AccessControlUnauthorizedAccount(address account, bytes32 role);

    /*//////////////////////////////////////////////////////////////
                               INITIALIZE
    //////////////////////////////////////////////////////////////*/

    // Initialize reverts when any dependency or admin is zero address
    function test_Initialize_Reverts_ZeroAddress() public {
        ATWOOGPassSale impl = new ATWOOGPassSale();
        bytes memory initData = abi.encodeCall(ATWOOGPassSale.initialize, (address(0), address(0), address(0), admin));
        vm.expectRevert(IATWOOGPassSale.AddressZero.selector);
        new ERC1967Proxy(address(impl), initData);
    }

    /*//////////////////////////////////////////////////////////////
                                PAUSABLE
    //////////////////////////////////////////////////////////////*/

    // Pause reverts when caller not pauser
    function test_Pause_RevertWhenCallerNotPauser() public {
        bytes32 pauserRole = sale.PAUSER_ROLE();
        vm.startPrank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, pauserRole));
        sale.pause();
        vm.stopPrank();
    }

    // Pause succeeds for pauser (and unpause)
    function test_Pause_SucceedsForPauser() public {
        vm.prank(admin);
        sale.pause();
        vm.prank(admin);
        sale.unpause();
    }

    /*//////////////////////////////////////////////////////////////
                                 SETTERS
    //////////////////////////////////////////////////////////////*/

    // Set price now independent of token; no token param
    function test_SetPrice_Works_IndependentOfToken() public {
        vm.prank(admin);
        sale.setPrice(IATWOOGPassSale.PassType.Champion, 1 ether);
    }

    // Buy reverts when price is zero
    function test_Buy_Reverts_PriceZero() public {
        // Open Pro sale and force price per type to zero, then attempt a buy
        vm.startPrank(admin);
        sale.setStartTime(IATWOOGPassSale.PassType.Pro, uint64(block.timestamp));
        sale.setPrice(IATWOOGPassSale.PassType.Pro, 0);
        vm.stopPrank();

        vm.startPrank(user);
        usdt.approve(address(sale), type(uint256).max);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassSale.PriceZero.selector, address(usdt)));
        sale.buy(address(usdt), IATWOOGPassSale.PassType.Pro);
        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                               UUPS UPGRADE
    //////////////////////////////////////////////////////////////*/

    // Upgrade reverts when unauthorized
    function test_Upgrade_Reverts_WhenUnauthorized() public {
        ATWOOGPassSaleV2 newImpl = new ATWOOGPassSaleV2();
        bytes32 adminRole = sale.ADMIN_ROLE();

        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, adminRole));
        IUUPSUpgradableCaller(address(sale)).upgradeToAndCall(address(newImpl), "");
    }

    // Upgrade succeeds as admin
    function test_Upgrade_Succeeds_AsAdmin() public {
        ATWOOGPassSaleV2 newImpl = new ATWOOGPassSaleV2();

        vm.prank(admin);
        IUUPSUpgradableCaller(address(sale)).upgradeToAndCall(address(newImpl), "");

        // verify new implementation method reachable via proxy
        uint256 v = ATWOOGPassSaleV2(payable(address(sale))).version();
        assertEq(v, 2);
    }

    /*//////////////////////////////////////////////////////////////
                              GETTERS
    //////////////////////////////////////////////////////////////*/

    function test_Getters_ReturnExpectedConfig() public {
        // Precondition from setup
        // Rookie price was set on usdt, and startTime configured only for Champion in setup.
        // We'll configure Rookie explicitly and assert getters
        vm.startPrank(admin);
        sale.setStartTime(IATWOOGPassSale.PassType.Rookie, uint64(block.timestamp));
        sale.setSupply(IATWOOGPassSale.PassType.Rookie, 7);
        sale.setPrice(IATWOOGPassSale.PassType.Rookie, 42 ether);
        vm.stopPrank();

        (uint256 remaining, uint64 startTime, uint256 price) = sale.getPassConfig(IATWOOGPassSale.PassType.Rookie);
        assertEq(remaining, 7);
        assertTrue(startTime >= uint64(block.timestamp));
        assertEq(price, 42 ether);

        assertEq(sale.remainingSupplyOf(IATWOOGPassSale.PassType.Rookie), 7);
        assertEq(sale.priceOf(IATWOOGPassSale.PassType.Rookie), 42 ether);
        assertEq(sale.startTimeOf(IATWOOGPassSale.PassType.Rookie), startTime);
    }

    /*//////////////////////////////////////////////////////////////
                              TREASURY WALLET
    //////////////////////////////////////////////////////////////*/

    function test_SetTreasuryWallet_Reverts_WhenNotAdmin() public {
        vm.prank(user);
        vm.expectRevert();
        sale.setTreasuryWallet(address(0x123));
    }

    function test_SetTreasuryWallet_Reverts_ZeroAddress() public {
        vm.prank(admin);
        vm.expectRevert(IATWOOGPassSale.AddressZero.selector);
        sale.setTreasuryWallet(address(0));
    }

    function test_SetTreasuryWallet_Succeeds_AsAdmin() public {
        address newTreasury = address(0x123);
        
        vm.prank(admin);
        sale.setTreasuryWallet(newTreasury);
        
        assertEq(sale.treasuryWallet(), newTreasury);
    }

    function test_SetTreasuryWallet_EmitsEvent() public {
        address newTreasury = address(0x123);
        
        vm.expectEmit(true, true, false, true);
        emit IATWOOGPassSale.TreasuryWalletSet(address(0), newTreasury);
        
        vm.prank(admin);
        sale.setTreasuryWallet(newTreasury);
    }

}


