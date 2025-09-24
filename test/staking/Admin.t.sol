// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {StakingBaseTest, StableMock} from "./helpers/StakingBase.t.sol";
import {IStaking} from "../../src/interfaces/IStaking.sol";
import {StakingV2, IUUPSUpgradableCaller} from "./helpers/StakingBase.t.sol";

contract StakingAdminTest is StakingBaseTest {
    
    // Mirror OZ AccessControl custom error for precise revert matching (account, role)
    error AccessControlUnauthorizedAccount(address account, bytes32 role);

    /*//////////////////////////////////////////////////////////////
                                 PAUSE
    //////////////////////////////////////////////////////////////*/

    function test_Pause_RevertWhenCallerNotPauser() public {
        // Non-pauser cannot pause
        bytes32 pauserRole = stakingContract.PAUSER_ROLE();
        vm.startPrank(user1);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user1, pauserRole));
        stakingContract.pause();
        vm.stopPrank();
    }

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

    function test_SetStableToken_RevertsAddressZero() public {
        // Arrange
        vm.prank(owner);
        
        // Act + Assert
        vm.expectRevert(abi.encodeWithSelector(IStaking.AddressZero.selector));
        stakingContract.setStableToken(address(0));
    }

    function test_SetStableToken_EmitsEvent() public {
        // Arrange
        vm.prank(owner);
        StableMock stable = new StableMock();
        
        // Act + Assert (event)
        vm.prank(owner);
        vm.expectEmit(false, false, false, true, address(stakingContract));
        emit IStaking.StableTokenUpdated(address(stable));
        stakingContract.setStableToken(address(stable));
    }

    /*//////////////////////////////////////////////////////////////
                        SET FRANCHISE TREASURY
    //////////////////////////////////////////////////////////////*/

    function test_SetFranchiseTreasury_RevertsAddressZero() public {
        // Arrange
        vm.prank(owner);
        
        // Act + Assert
        vm.expectRevert(abi.encodeWithSelector(IStaking.AddressZero.selector));
        stakingContract.setFranchiseTreasury(bytes32(uint256(99)), address(0));
    }

    function test_SetFranchiseTreasury_EmitsEvent() public {
        // Arrange
        uint256 fid = 77;
        address treasury = makeAddr("treasury");
        
        // Act + Assert (event)
        vm.prank(owner);
        vm.expectEmit(true, false, false, true, address(stakingContract));
        emit IStaking.FranchiseTreasuryUpdated(bytes32(fid), treasury);
        stakingContract.setFranchiseTreasury(bytes32(fid), treasury);
    }

    /*//////////////////////////////////////////////////////////////
                         SET MEMBERSHIP NFT
    //////////////////////////////////////////////////////////////*/

    function test_SetMembershipNft_RevertsAddressZero() public {
        // Arrange
        vm.prank(owner);
        
        // Act + Assert
        vm.expectRevert(abi.encodeWithSelector(IStaking.AddressZero.selector));
        stakingContract.setMembershipNft(bytes32(uint256(42)), bytes32(uint256(24)), address(0));
    }

    function test_SetMembershipNft_EmitsEvent() public {
        // Arrange
        uint256 fid = 88;
        uint256 tid = 99;
        address nftAddr = address(membershipNft);
        
        // Act + Assert (event)
        vm.prank(owner);
        vm.expectEmit(true, true, false, true, address(stakingContract));
        emit IStaking.MembershipNftUpdated(bytes32(fid), bytes32(tid), nftAddr);
        stakingContract.setMembershipNft(bytes32(fid), bytes32(tid), nftAddr);
    }

    /*//////////////////////////////////////////////////////////////
                        SET TOURNAMENT WINDOW
    //////////////////////////////////////////////////////////////*/

    function test_SetTournamentWindow_Reverts_InvalidWindow() public {
        uint256 tid = 123;
        uint64 start = 0;
        uint64 end = 1000;
        vm.prank(owner);
        vm.expectRevert(abi.encodeWithSelector(IStaking.InvalidTournamentWindow.selector, bytes32(tid), start, end));
        stakingContract.setTournamentWindow(bytes32(tid), start, end);
    }

    function test_SetTournamentWindow_EmitsEvent_Succeeds() public {
        // Arrange
        uint256 tid = 124;
        uint64 start = uint64(block.timestamp + 10);
        uint64 end = uint64(start + 7 days);

        // Act + Assert (event)
        vm.prank(owner);
        vm.expectEmit(true, false, false, true, address(stakingContract));
        emit IStaking.TournamentWindowUpdated(bytes32(tid), start, end);
        stakingContract.setTournamentWindow(bytes32(tid), start, end);
    }

    /*//////////////////////////////////////////////////////////////
                               UUPS UPGRADE
    //////////////////////////////////////////////////////////////*/

    function test_Upgrade_Reverts_WhenUnauthorized() public {
        StakingV2 newImpl = new StakingV2();
        bytes32 adminRole = stakingContract.ADMIN_ROLE();

        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user1, adminRole));
        IUUPSUpgradableCaller(address(stakingContract)).upgradeToAndCall(address(newImpl), "");
    }

    function test_Upgrade_Succeeds_AsAdmin() public {
        StakingV2 newImpl = new StakingV2();

        vm.prank(owner);
        IUUPSUpgradableCaller(address(stakingContract)).upgradeToAndCall(address(newImpl), "");

        // verify new implementation method reachable via proxy
        uint256 v = StakingV2(address(stakingContract)).version();
        assertEq(v, 2);
    }
}


