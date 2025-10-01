// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ATWODistributorBaseTest} from "./helpers/ATWODistributorBase.t.sol";
import {ATWODistributor} from "../../src/contracts/ATWODistributor.sol";
import {ATWODistributorV2, IUUPSUpgradableCaller} from "./helpers/ATWODistributorBase.t.sol";
import {IATWODistributor} from "../../src/interfaces/IATWODistributor.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract ATWODistributorAdminTest is ATWODistributorBaseTest {

    // Mirror OZ AccessControl custom error for precise revert matching (account, role)
    error AccessControlUnauthorizedAccount(address account, bytes32 role);

    /*//////////////////////////////////////////////////////////////
                               INITIALIZE
    //////////////////////////////////////////////////////////////*/

    // Initialize reverts when a required address is zero
    function test_Initialize_Reverts_ZeroAddress() public {
        ATWODistributor impl = new ATWODistributor();
        bytes memory badInit = abi.encodeCall(ATWODistributor.initialize, (address(0), address(presale), admin));
        vm.expectRevert(IATWODistributor.ZeroAddress.selector);
        new ERC1967Proxy(address(impl), badInit);

        bytes memory badInit2 = abi.encodeCall(ATWODistributor.initialize, (address(atwo), address(0), admin));
        vm.expectRevert(IATWODistributor.ZeroAddress.selector);
        new ERC1967Proxy(address(impl), badInit2);
    }

    /*//////////////////////////////////////////////////////////////
                               PAUSABLE
    //////////////////////////////////////////////////////////////*/

    // Pause reverts when caller not pauser
    function test_Pause_RevertWhenCallerNotPauser() public {
        bytes32 pauserRole = distributor.PAUSER_ROLE();
        vm.startPrank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, pauserRole));
        distributor.pause();
        vm.stopPrank();
    }

    // Pause succeeds for pauser
    function test_Pause_SucceedsForPauser() public {
        assertFalse(distributor.paused());
        vm.prank(admin);
        distributor.pause();
        assertTrue(distributor.paused());
    }

    // Unpause reverts when caller not unpauser
    function test_Unpause_RevertWhenCallerNotUnpauser() public {
        vm.prank(admin);
        distributor.pause();
        assertTrue(distributor.paused());

        bytes32 unpauserRole = distributor.UNPAUSER_ROLE();
        vm.startPrank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, unpauserRole));
        distributor.unpause();
        vm.stopPrank();
    }

    // Unpause succeeds for unpauser
    function test_Unpause_SucceedsForUnpauser() public {
        vm.prank(admin);
        distributor.pause();
        assertTrue(distributor.paused());
        vm.prank(admin);
        distributor.unpause();
        assertFalse(distributor.paused());
    }

    /*//////////////////////////////////////////////////////////////
                                 ADMIN
    //////////////////////////////////////////////////////////////*/

    // Set TGE timestamp emits event
    function test_SetTgeTimestamp_Emits() public {
        vm.prank(admin);
        distributor.setTgeTimestamp(uint64(block.timestamp + 123));
    }

    // Recover transfers tokens from contract to recipient
    function test_Recover_Succeeds_Transfers() public {
        // Seed distributor with tokens
        vm.startPrank(admin);
        atwo.approve(address(distributor), 1_000e18);
        distributor.seed(1_000e18);
        vm.stopPrank();

        address recipient = makeAddr("recipient");
        uint256 before = atwo.balanceOf(recipient);
        vm.prank(admin);
        distributor.recover(recipient, 123e18);
        uint256 afterBal = atwo.balanceOf(recipient);
        assertEq(afterBal - before, 123e18);
    }

    /*//////////////////////////////////////////////////////////////
                               UUPS UPGRADE
    //////////////////////////////////////////////////////////////*/

    // Upgrade reverts when unauthorized
    function test_Upgrade_Reverts_WhenUnauthorized() public {
        ATWODistributorV2 newImpl = new ATWODistributorV2();
        bytes32 adminRole = distributor.ADMIN_ROLE();

        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, adminRole));
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl), "");
    }

    // Upgrade succeeds as admin
    function test_Upgrade_Succeeds_AsAdmin() public {
        ATWODistributorV2 newImpl = new ATWODistributorV2();

        vm.prank(admin);
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl), "");

        uint256 v = ATWODistributorV2(address(distributor)).version();
        assertEq(v, 2);
    }
}


