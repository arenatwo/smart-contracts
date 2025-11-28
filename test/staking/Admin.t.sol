// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {ATWOStakingBaseTest, StableMock} from "./helpers/ATWOStakingBase.t.sol";
import {IATWOStaking} from "../../src/interfaces/IATWOStaking.sol";
import {ATWOStakingV2, IUUPSUpgradableCaller} from "./helpers/ATWOStakingBase.t.sol";
import {ATWOUpgradeProxyTimelock} from "../../src/contracts/ATWOUpgradeProxyTimelock.sol";

contract ATWOStakingAdminTest is ATWOStakingBaseTest {
    
    // Mirror OZ AccessControl custom error for precise revert matching (account, role)
    error AccessControlUnauthorizedAccount(address account, bytes32 role);

    /*//////////////////////////////////////////////////////////////
                                 PAUSE
    //////////////////////////////////////////////////////////////*/

    // Pause reverts when caller not pauser
    function test_Pause_RevertWhenCallerNotPauser() public {
        // Non-pauser cannot pause
        bytes32 pauserRole = stakingContract.PAUSER_ROLE();
        vm.startPrank(user1);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user1, pauserRole));
        stakingContract.pause();
        vm.stopPrank();
    }

    // Pause succeeds for pauser
    function test_Pause_SucceedsForPauser() public {
        // Owner (pauser) can pause
        assertFalse(stakingContract.paused());
        vm.prank(owner);
        stakingContract.pause();
        assertTrue(stakingContract.paused());
    }

    /*//////////////////////////////////////////////////////////////
                                UNPAUSE
    //////////////////////////////////////////////////////////////*/

    // Unpause reverts when caller not unpauser
    function test_Unpause_RevertWhenCallerNotUnpauser() public {
        // First pause by owner
        vm.prank(owner);
        stakingContract.pause();
        assertTrue(stakingContract.paused());

        // Non-unpauser cannot unpause
        bytes32 unpauserRole = stakingContract.UNPAUSER_ROLE();
        vm.startPrank(user1);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user1, unpauserRole));
        stakingContract.unpause();
        vm.stopPrank();
    }

    // Unpause succeeds for unpauser
    function test_Unpause_SucceedsForUnpauser() public {
        // First pause by owner
        vm.prank(owner);
        stakingContract.pause();
        assertTrue(stakingContract.paused());

        // Owner (unpauser) can unpause
        vm.prank(owner);
        stakingContract.unpause();
        assertFalse(stakingContract.paused());
    }

    /*//////////////////////////////////////////////////////////////
                           SET STABLE TOKEN
    //////////////////////////////////////////////////////////////*/

    // Set stable token reverts when address zero
    function test_SetStableToken_RevertsAddressZero() public {
        // Arrange
        vm.prank(owner);
        
        // Act + Assert
        vm.expectRevert(abi.encodeWithSelector(IATWOStaking.AddressZero.selector));
        stakingContract.setStableToken(address(0));
    }

    // Set stable token emits event
    function test_SetStableToken_EmitsEvent() public {
        // Arrange
        vm.prank(owner);
        StableMock stable = new StableMock();
        
        // Act + Assert (event)
        vm.prank(owner);
        vm.expectEmit(false, false, false, true, address(stakingContract));
        emit IATWOStaking.StableTokenUpdated(address(stable));
        stakingContract.setStableToken(address(stable));
    }

    /*//////////////////////////////////////////////////////////////
                        SET TEAM TREASURY
    //////////////////////////////////////////////////////////////*/

    // Set team treasury reverts when address zero
    function test_SetTeamTreasury_RevertsAddressZero() public {
        // Arrange
        vm.prank(owner);
        
        // Act + Assert
        vm.expectRevert(abi.encodeWithSelector(IATWOStaking.AddressZero.selector));
        stakingContract.setTeamTreasury(bytes32(uint256(99)), address(0));
    }

    // Set team treasury emits event
    function test_SetTeamTreasury_EmitsEvent() public {
        // Arrange
        uint256 tid = 88;
        address treasury = makeAddr("treasury");
        
        // Act + Assert (event)
        vm.prank(owner);
        vm.expectEmit(true, false, false, true, address(stakingContract));
        emit IATWOStaking.TeamTreasuryUpdated(bytes32(tid), treasury);
        stakingContract.setTeamTreasury(bytes32(tid), treasury);
    }

    /*//////////////////////////////////////////////////////////////
                         SET MEMBERSHIP NFT
    //////////////////////////////////////////////////////////////*/

    // Set membership NFT reverts when address zero
    function test_SetMembershipNft_RevertsAddressZero() public {
        // Arrange
        vm.prank(owner);
        
        // Act + Assert
        vm.expectRevert(abi.encodeWithSelector(IATWOStaking.AddressZero.selector));
        stakingContract.setMemberNft(bytes32(uint256(24)), bytes32(uint256(24)), address(0));
    }

    // Set membership NFT emits event
    function test_SetMembershipNft_EmitsEvent() public {
        // Arrange
        uint256 fid = 88;
        uint256 tid = 99;
        address nftAddr = address(membershipNft);
        
        // Act + Assert (event)
        vm.prank(owner);
        vm.expectEmit(true, true, false, true, address(stakingContract));
        emit IATWOStaking.MemberNftUpdated(bytes32(fid), bytes32(tid), nftAddr);
        stakingContract.setMemberNft(bytes32(fid), bytes32(tid), nftAddr);
    }

    /*//////////////////////////////////////////////////////////////
                        SET LEAGUE WINDOW
    //////////////////////////////////////////////////////////////*/

    // Set league window reverts when invalid
    function test_SetLeagueWindow_Reverts_InvalidWindow() public {
        uint256 tid = 123;
        uint64 start = 0;
        uint64 end = 1000;
        vm.prank(owner);
        vm.expectRevert(abi.encodeWithSelector(IATWOStaking.InvalidLeagueWindow.selector, bytes32(tid), start, end));
        stakingContract.setLeagueWindow(bytes32(tid), start, end);
    }

    // Set league window emits event and succeeds
    function test_SetLeagueWindow_EmitsEvent_Succeeds() public {
        // Arrange
        uint256 tid = 124;
        uint64 start = uint64(block.timestamp + 10);
        uint64 end = uint64(start + 7 days);

        // Act + Assert (event)
        vm.prank(owner);
        vm.expectEmit(true, false, false, true, address(stakingContract));
        emit IATWOStaking.LeagueWindowUpdated(bytes32(tid), start, end);
        stakingContract.setLeagueWindow(bytes32(tid), start, end);
    }

    /*//////////////////////////////////////////////////////////////
                               UUPS UPGRADE
    //////////////////////////////////////////////////////////////*/

    // Upgrade reverts when unauthorized
    function test_Upgrade_Reverts_WhenUnauthorized() public {
        ATWOStakingV2 newImpl = new ATWOStakingV2();
        bytes32 adminRole = stakingContract.ADMIN_ROLE();

        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user1, adminRole));
        IUUPSUpgradableCaller(address(stakingContract)).upgradeToAndCall(address(newImpl), "");
    }

    // Upgrade succeeds as admin
    function test_Upgrade_Succeeds_AsAdmin() public {
        ATWOStakingV2 newImpl = new ATWOStakingV2();

        vm.prank(owner);
        IUUPSUpgradableCaller(address(stakingContract)).upgradeToAndCall(address(newImpl), "");

        // verify new implementation method reachable via proxy
        uint256 v = ATWOStakingV2(address(stakingContract)).version();
        assertEq(v, 2);
    }

    /*//////////////////////////////////////////////////////////////
                           UPGRADE TIMELOCK
    //////////////////////////////////////////////////////////////*/

    // First upgrade succeeds immediately (no previous upgrade)
    function test_Upgrade_Succeeds_FirstUpgradeImmediately() public {
        ATWOStakingV2 newImpl = new ATWOStakingV2();
        
        // Verify lastUpgradeTime is 0 initially
        assertEq(stakingContract.lastUpgradeTime(), 0);
        
        vm.prank(owner);
        IUUPSUpgradableCaller(address(stakingContract)).upgradeToAndCall(address(newImpl), "");
        
        // Verify upgrade succeeded
        uint256 v = ATWOStakingV2(address(stakingContract)).version();
        assertEq(v, 2);
        
        // Verify lastUpgradeTime was updated
        assertEq(stakingContract.lastUpgradeTime(), block.timestamp);
    }

    // Second upgrade reverts if timelock delay has not passed
    function test_Upgrade_Reverts_TimelockNotPassed() public {
        ATWOStakingV2 newImpl1 = new ATWOStakingV2();
        ATWOStakingV2 newImpl2 = new ATWOStakingV2();
        
        uint64 delay = stakingContract.upgradeTimelockDelay();
        
        // First upgrade succeeds
        vm.prank(owner);
        IUUPSUpgradableCaller(address(stakingContract)).upgradeToAndCall(address(newImpl1), "");
        
        // Get the actual lastUpgradeTime after first upgrade
        uint64 lastUpgradeTime = stakingContract.lastUpgradeTime();
        
        // Warp to just before delay has passed (should still revert)
        vm.warp(lastUpgradeTime + delay - 1);
        
        // Try second upgrade before delay has passed (should revert)
        vm.prank(owner);
        vm.expectRevert(
            abi.encodeWithSelector(
                ATWOUpgradeProxyTimelock.UpgradeNotAuthorized.selector,
                address(newImpl2),
                lastUpgradeTime + delay,
                lastUpgradeTime + delay - 1
            )
        );
        IUUPSUpgradableCaller(address(stakingContract)).upgradeToAndCall(address(newImpl2), "");
    }

    // Second upgrade succeeds after timelock delay has passed
    function test_Upgrade_Succeeds_AfterTimelockDelay() public {
        ATWOStakingV2 newImpl1 = new ATWOStakingV2();
        ATWOStakingV2 newImpl2 = new ATWOStakingV2();
        
        uint64 initialTime = uint64(block.timestamp);
        uint64 delay = stakingContract.upgradeTimelockDelay();
        
        // First upgrade succeeds
        vm.prank(owner);
        IUUPSUpgradableCaller(address(stakingContract)).upgradeToAndCall(address(newImpl1), "");
        
        // Warp to exactly when delay has passed
        vm.warp(initialTime + delay);
        
        // Second upgrade should succeed
        vm.prank(owner);
        IUUPSUpgradableCaller(address(stakingContract)).upgradeToAndCall(address(newImpl2), "");
        
        // Verify upgrade succeeded
        uint256 v = ATWOStakingV2(address(stakingContract)).version();
        assertEq(v, 2);
        
        // Verify lastUpgradeTime was updated
        assertEq(stakingContract.lastUpgradeTime(), initialTime + delay);
    }

    // Admin can set upgrade timelock delay
    function test_SetUpgradeTimelockDelay_Succeeds() public {
        uint64 newDelay = 14 days;
        
        vm.prank(owner);
        stakingContract.setUpgradeTimelockDelay(newDelay);
        
        assertEq(stakingContract.upgradeTimelockDelay(), newDelay);
    }

    // Set upgrade timelock delay reverts when not admin
    function test_SetUpgradeTimelockDelay_Reverts_NotAdmin() public {
        bytes32 adminRole = stakingContract.ADMIN_ROLE();
        
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user1, adminRole));
        stakingContract.setUpgradeTimelockDelay(14 days);
    }

    // Upgrade succeeds when timelock delay is reduced to a value that has already passed
    function test_Upgrade_Succeeds_WhenDelayReducedToPassedValue() public {
        ATWOStakingV2 newImpl1 = new ATWOStakingV2();
        ATWOStakingV2 newImpl2 = new ATWOStakingV2();
        
        uint64 initialDelay = stakingContract.upgradeTimelockDelay(); // 1 day
        
        // First upgrade succeeds
        vm.prank(owner);
        IUUPSUpgradableCaller(address(stakingContract)).upgradeToAndCall(address(newImpl1), "");
        
        uint64 lastUpgradeTime = stakingContract.lastUpgradeTime();
        
        // Warp forward by 12 hours (less than the 1 day delay)
        vm.warp(lastUpgradeTime + 12 hours);
        
        // Try upgrade with original delay (should revert - only 12 hours passed, need 1 day)
        vm.prank(owner);
        vm.expectRevert(
            abi.encodeWithSelector(
                ATWOUpgradeProxyTimelock.UpgradeNotAuthorized.selector,
                address(newImpl2),
                lastUpgradeTime + initialDelay,
                lastUpgradeTime + 12 hours
            )
        );
        IUUPSUpgradableCaller(address(stakingContract)).upgradeToAndCall(address(newImpl2), "");
        
        // Reduce delay to 6 hours (which has already passed - 12 hours > 6 hours)
        uint64 newDelay = 6 hours;
        vm.prank(owner);
        stakingContract.setUpgradeTimelockDelay(newDelay);
        
        // Now upgrade should succeed because 12 hours >= 6 hours
        vm.prank(owner);
        IUUPSUpgradableCaller(address(stakingContract)).upgradeToAndCall(address(newImpl2), "");
        
        uint256 v = ATWOStakingV2(address(stakingContract)).version();
        assertEq(v, 2);
        
        // Verify lastUpgradeTime was updated
        assertEq(stakingContract.lastUpgradeTime(), lastUpgradeTime + 12 hours);
    }
}


