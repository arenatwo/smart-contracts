// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ATWOOGPassBaseTest} from "./helpers/ATWOOGPassBase.t.sol";
import {IATWOOGPassSale} from "../../../src/interfaces/IATWOOGPassSale.sol";
import {ATWOOGPassSale} from "../../../src/contracts/ATWOOGPassSale.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {StableCoinMock} from "../../../script/mocks/StableCoinMock.sol";
import {ATWOOGPassSaleV2, IUUPSUpgradableCaller} from "./helpers/ATWOOGPassBase.t.sol";

contract ATWOOGPassSaleAdminTest is ATWOOGPassBaseTest {

    // Mirror OZ AccessControl custom error for precise revert matching (account, role)
    error AccessControlUnauthorizedAccount(address account, bytes32 role);

    /*//////////////////////////////////////////////////////////////
                               INITIALIZE
    //////////////////////////////////////////////////////////////*/

    // Initialize reverts when ogPass or admin is zero address
    function test_Initialize_Reverts_ZeroAddress() public {
        ATWOOGPassSale impl = new ATWOOGPassSale();
        bytes memory initData = abi.encodeCall(ATWOOGPassSale.initialize, (address(0), admin));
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

    // Set price reverts when token not allowed
    function test_SetPrice_Reverts_TokenNotAllowed() public {
        address other = address(new StableCoinMock("Other", "OTH", address(this)));
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassSale.TokenNotAllowed.selector, other));
        sale.setPrice(other, IATWOOGPassSale.PassType.Champion, 1 ether);
    }

    // Buy reverts when price is zero
    function test_Buy_Reverts_PriceZero() public {
        // Open Pro sale and force price per type to zero, then attempt a buy
        vm.startPrank(admin);
        sale.setStartTime(IATWOOGPassSale.PassType.Pro, uint64(block.timestamp));
        sale.setPrice(address(usdt), IATWOOGPassSale.PassType.Pro, 0);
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
        uint256 v = ATWOOGPassSaleV2(address(sale)).version();
        assertEq(v, 2);
    }
}


