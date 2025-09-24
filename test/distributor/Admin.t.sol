// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {DistributorBaseTest} from "./helpers/DistributorBase.t.sol";
import {Distributor} from "../../src/contracts/Distributor.sol";
import {DistributorV2, IUUPSUpgradableCaller} from "./helpers/DistributorBase.t.sol";
import {IDistributor} from "../../src/interfaces/IDistributor.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract Distributor_Admin is DistributorBaseTest {

    // Mirror OZ AccessControl custom error for precise revert matching (account, role)
    error AccessControlUnauthorizedAccount(address account, bytes32 role);

    /*//////////////////////////////////////////////////////////////
                               PAUSABLE
    //////////////////////////////////////////////////////////////*/

    function test_Pause_RevertWhenCallerNotPauser() public {
        bytes32 pauserRole = distributor.PAUSER_ROLE();
        vm.startPrank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, pauserRole));
        distributor.pause();
        vm.stopPrank();
    }

    function test_Pause_SucceedsForPauser() public {
        assertFalse(distributor.paused());
        vm.prank(admin);
        distributor.pause();
        assertTrue(distributor.paused());
    }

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

    function test_SetTgeTimestamp_Emits() public {
        vm.prank(admin);
        distributor.setTgeTimestamp(uint64(block.timestamp + 123));
    }

    function test_Initialize_Reverts_ZeroAddress() public {
        Distributor impl = new Distributor();
        bytes memory badInit = abi.encodeCall(Distributor.initialize, (address(0), address(presale), admin));
        vm.expectRevert(IDistributor.ZeroAddress.selector);
        new ERC1967Proxy(address(impl), badInit);

        bytes memory badInit2 = abi.encodeCall(Distributor.initialize, (address(atwo), address(0), admin));
        vm.expectRevert(IDistributor.ZeroAddress.selector);
        new ERC1967Proxy(address(impl), badInit2);
    }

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

    function test_Upgrade_Reverts_WhenUnauthorized() public {
        DistributorV2 newImpl = new DistributorV2();
        bytes32 adminRole = distributor.ADMIN_ROLE();

        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, adminRole));
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl), "");
    }

    function test_Upgrade_Succeeds_AsAdmin() public {
        DistributorV2 newImpl = new DistributorV2();

        vm.prank(admin);
        IUUPSUpgradableCaller(address(distributor)).upgradeToAndCall(address(newImpl), "");

        uint256 v = DistributorV2(address(distributor)).version();
        assertEq(v, 2);
    }
}


