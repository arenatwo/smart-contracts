// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {ATWOVotingBaseTest} from "./helpers/ATWOVotingBase.t.sol";
import {ATWOVoting} from "../../src/contracts/ATWOVoting.sol";
import {IATWOVoting} from "../../src/interfaces/IATWOVoting.sol";
import {ATWOUpgradeProxyTimelock} from "../../src/contracts/ATWOUpgradeProxyTimelock.sol";

interface IUUPSUpgradableCaller {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

contract ATWOVotingV2 is ATWOVoting {
    function version() external pure returns (uint256) { return 2; }
}

contract ATWOVotingAdminTest is ATWOVotingBaseTest {

    // Mirror OZ AccessControl custom error for precise revert matching (account, role)
    error AccessControlUnauthorizedAccount(address account, bytes32 role);

    /*//////////////////////////////////////////////////////////////
                               PAUSABLE
    //////////////////////////////////////////////////////////////*/

    // Pause reverts when caller not pauser
    function test_Pause_RevertWhenCallerNotPauser() public {
        bytes32 pauserRole = ATWOVoting(address(voting)).PAUSER_ROLE();
        vm.startPrank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, pauserRole));
        voting.pause();
        vm.stopPrank();
    }

    // Pause succeeds for pauser
    function test_Pause_SucceedsForPauser() public {
        assertFalse(voting.paused());
        vm.prank(admin);
        voting.pause();
        assertTrue(voting.paused());
    }

    // Unpause reverts when caller not unpauser
    function test_Unpause_RevertWhenCallerNotUnpauser() public {
        vm.prank(admin);
        voting.pause();
        assertTrue(voting.paused());
        bytes32 unpauserRole = ATWOVoting(address(voting)).UNPAUSER_ROLE();
        vm.startPrank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, unpauserRole));
        voting.unpause();
        vm.stopPrank();
    }

    // Unpause succeeds for unpauser
    function test_Unpause_SucceedsForUnpauser() public {
        vm.prank(admin);
        voting.pause();
        assertTrue(voting.paused());
        vm.prank(admin);
        voting.unpause();
        assertFalse(voting.paused());
    }
    
    /*//////////////////////////////////////////////////////////////
                           ADMIN CONFIGURATION
    //////////////////////////////////////////////////////////////*/

    // Set treasury reverts when address is zero
    function test_SetTreasury_Reverts_ZeroAddress() public {
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOVoting.AddressZero.selector));
        voting.setTreasury(address(0));
    }

    // Set treasury emits event
    function test_SetTreasury_EmitsEvent() public {
        address newTreasury = makeAddr("newTreasury");
        vm.prank(admin);
        vm.expectEmit();
        emit IATWOVoting.TreasuryUpdated(newTreasury);
        voting.setTreasury(newTreasury);
    }

    // Set price per vote emits event
    function test_SetPricePerVote_EmitsEvent() public {
        vm.prank(admin);
        vm.expectEmit();
        emit IATWOVoting.PricePerVoteUpdated(bytes32(uint256(1)), bytes32(uint256(1)), bytes32(uint256(1)), 2 ether);
        voting.setPricePerVote(bytes32(uint256(1)), bytes32(uint256(1)), bytes32(uint256(1)), 2 ether);
    }

    // Open and close question emit events
    function test_OpenCloseQuestion_Emits() public {
        vm.prank(admin);
        vm.expectEmit();
        emit IATWOVoting.QuestionOpened(bytes32(uint256(2)), bytes32(uint256(3)), bytes32(uint256(4)));
        voting.openQuestion(bytes32(uint256(2)), bytes32(uint256(3)), bytes32(uint256(4)));

        vm.prank(admin);
        vm.expectEmit();
        emit IATWOVoting.QuestionClosed(bytes32(uint256(2)), bytes32(uint256(3)), bytes32(uint256(4)));
        voting.closeQuestion(bytes32(uint256(2)), bytes32(uint256(3)), bytes32(uint256(4)));
    }

    // Set question options batch enable works
    function test_SetQuestionOptions_BatchEnable() public {
        vm.startPrank(admin);
        voting.openQuestion(bytes32(uint256(10)), bytes32(uint256(11)), bytes32(uint256(12)));
        bytes32[] memory options = new bytes32[](3);
        options[0] = bytes32(uint256(1)); options[1] = bytes32(uint256(2)); options[2] = bytes32(uint256(3));
        voting.setQuestionOptions(bytes32(uint256(10)), bytes32(uint256(11)), bytes32(uint256(12)), options, true);
        vm.stopPrank();

        assertTrue(voting.isOptionEnabled(bytes32(uint256(10)), bytes32(uint256(11)), bytes32(uint256(12)), bytes32(uint256(1))));
        assertTrue(voting.isOptionEnabled(bytes32(uint256(10)), bytes32(uint256(11)), bytes32(uint256(12)), bytes32(uint256(2))));
        assertTrue(voting.isOptionEnabled(bytes32(uint256(10)), bytes32(uint256(11)), bytes32(uint256(12)), bytes32(uint256(3))));
    }
    
    /*//////////////////////////////////////////////////////////////
                               UUPS UPGRADE
    //////////////////////////////////////////////////////////////*/
    
    // Upgrade reverts when unauthorized
    function test_Upgrade_Reverts_WhenUnauthorized() public {
        ATWOVotingV2 newImpl = new ATWOVotingV2();
        bytes32 adminRole = ATWOVoting(address(voting)).ADMIN_ROLE();

        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, adminRole));
        IUUPSUpgradableCaller(address(voting)).upgradeToAndCall(address(newImpl), "");
    }

    // Upgrade succeeds as admin
    function test_Upgrade_Succeeds_AsAdmin() public {
        ATWOVotingV2 newImpl = new ATWOVotingV2();

        vm.prank(admin);
        IUUPSUpgradableCaller(address(voting)).upgradeToAndCall(address(newImpl), "");

        // call through proxy using the new implementation
        uint256 v = ATWOVotingV2(address(voting)).version();
        assertEq(v, 2);
    }

    /*//////////////////////////////////////////////////////////////
                           UPGRADE TIMELOCK
    //////////////////////////////////////////////////////////////*/

    // First upgrade succeeds immediately (no previous upgrade)
    function test_Upgrade_Succeeds_FirstUpgradeImmediately() public {
        ATWOVotingV2 newImpl = new ATWOVotingV2();
        
        // Verify lastUpgradeTime is 0 initially
        assertEq(ATWOVoting(address(voting)).lastUpgradeTime(), 0);
        
        vm.prank(admin);
        IUUPSUpgradableCaller(address(voting)).upgradeToAndCall(address(newImpl), "");
        
        // Verify upgrade succeeded
        uint256 v = ATWOVotingV2(address(voting)).version();
        assertEq(v, 2);
        
        // Verify lastUpgradeTime was updated
        assertEq(ATWOVoting(address(voting)).lastUpgradeTime(), block.timestamp);
    }

    // Second upgrade reverts if timelock delay has not passed
    function test_Upgrade_Reverts_TimelockNotPassed() public {
        ATWOVotingV2 newImpl1 = new ATWOVotingV2();
        ATWOVotingV2 newImpl2 = new ATWOVotingV2();
        
        uint64 delay = ATWOVoting(address(voting)).upgradeTimelockDelay();
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(voting)).upgradeToAndCall(address(newImpl1), "");
        
        // Get the actual lastUpgradeTime after first upgrade
        uint64 lastUpgradeTime = ATWOVoting(address(voting)).lastUpgradeTime();
        
        // Warp to just before delay has passed (should still revert)
        vm.warp(lastUpgradeTime + delay - 1);
        
        // Try second upgrade before delay has passed (should revert)
        vm.prank(admin);
        vm.expectRevert(
            abi.encodeWithSelector(
                ATWOUpgradeProxyTimelock.UpgradeNotAuthorized.selector,
                address(newImpl2),
                lastUpgradeTime + delay,
                lastUpgradeTime + delay - 1
            )
        );
        IUUPSUpgradableCaller(address(voting)).upgradeToAndCall(address(newImpl2), "");
    }

    // Second upgrade succeeds after timelock delay has passed
    function test_Upgrade_Succeeds_AfterTimelockDelay() public {
        ATWOVotingV2 newImpl1 = new ATWOVotingV2();
        ATWOVotingV2 newImpl2 = new ATWOVotingV2();
        
        uint64 initialTime = uint64(block.timestamp);
        uint64 delay = ATWOVoting(address(voting)).upgradeTimelockDelay();
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(voting)).upgradeToAndCall(address(newImpl1), "");
        
        // Warp to exactly when delay has passed
        vm.warp(initialTime + delay);
        
        // Second upgrade should succeed
        vm.prank(admin);
        IUUPSUpgradableCaller(address(voting)).upgradeToAndCall(address(newImpl2), "");
        
        // Verify upgrade succeeded
        uint256 v = ATWOVotingV2(address(voting)).version();
        assertEq(v, 2);
        
        // Verify lastUpgradeTime was updated
        assertEq(ATWOVoting(address(voting)).lastUpgradeTime(), initialTime + delay);
    }

    // Admin can set upgrade timelock delay
    function test_SetUpgradeTimelockDelay_Succeeds() public {
        uint64 newDelay = 14 days;
        
        vm.prank(admin);
        voting.setUpgradeTimelockDelay(newDelay);
        
        assertEq(ATWOVoting(address(voting)).upgradeTimelockDelay(), newDelay);
    }

    // Set upgrade timelock delay reverts when not admin
    function test_SetUpgradeTimelockDelay_Reverts_NotAdmin() public {
        bytes32 adminRole = ATWOVoting(address(voting)).ADMIN_ROLE();
        
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, adminRole));
        voting.setUpgradeTimelockDelay(14 days);
    }

    // Upgrade succeeds when timelock delay is reduced to a value that has already passed
    function test_Upgrade_Succeeds_WhenDelayReducedToPassedValue() public {
        ATWOVotingV2 newImpl1 = new ATWOVotingV2();
        ATWOVotingV2 newImpl2 = new ATWOVotingV2();
        
        uint64 initialDelay = ATWOVoting(address(voting)).upgradeTimelockDelay(); // 1 day
        
        // First upgrade succeeds
        vm.prank(admin);
        IUUPSUpgradableCaller(address(voting)).upgradeToAndCall(address(newImpl1), "");
        
        uint64 lastUpgradeTime = ATWOVoting(address(voting)).lastUpgradeTime();
        
        // Warp forward by 12 hours (less than the 1 day delay)
        vm.warp(lastUpgradeTime + 12 hours);
        
        // Try upgrade with original delay (should revert - only 12 hours passed, need 1 day)
        vm.prank(admin);
        vm.expectRevert(
            abi.encodeWithSelector(
                ATWOUpgradeProxyTimelock.UpgradeNotAuthorized.selector,
                address(newImpl2),
                lastUpgradeTime + initialDelay,
                lastUpgradeTime + 12 hours
            )
        );
        IUUPSUpgradableCaller(address(voting)).upgradeToAndCall(address(newImpl2), "");
        
        // Reduce delay to 6 hours (which has already passed - 12 hours > 6 hours)
        uint64 newDelay = 6 hours;
        vm.prank(admin);
        voting.setUpgradeTimelockDelay(newDelay);
        
        // Now upgrade should succeed because 12 hours >= 6 hours
        vm.prank(admin);
        IUUPSUpgradableCaller(address(voting)).upgradeToAndCall(address(newImpl2), "");
        
        uint256 v = ATWOVotingV2(address(voting)).version();
        assertEq(v, 2);
        
        // Verify lastUpgradeTime was updated
        assertEq(ATWOVoting(address(voting)).lastUpgradeTime(), lastUpgradeTime + 12 hours);
    }
}
