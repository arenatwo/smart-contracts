// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {VotingBaseTest} from "./helpers/VotingBase.t.sol";
import {Voting} from "../../src/contracts/Voting.sol";
import {IVoting} from "../../src/interfaces/IVoting.sol";

error AccessControlUnauthorizedAccount(address account, bytes32 role);

interface IUUPSUpgradableCaller {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

contract VotingV2 is Voting {
    function version() external pure returns (uint256) { return 2; }
}

contract VotingAdminTest is VotingBaseTest {
    
    /*//////////////////////////////////////////////////////////////
                           ROLE RESTRICTIONS
    //////////////////////////////////////////////////////////////*/
    
    function testPauseUnpause_RoleRestrictions() public {
        // Only PAUSER_ROLE can pause
        bytes32 pauser = Voting(address(voting)).PAUSER_ROLE();
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, pauser));
        voting.pause();

        vm.prank(admin);
        voting.pause();
        assertTrue(voting.paused());

        // Only UNPAUSER_ROLE can unpause
        bytes32 unpauser = Voting(address(voting)).UNPAUSER_ROLE();
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, unpauser));
        voting.unpause();

        vm.prank(admin);
        voting.unpause();
        assertFalse(voting.paused());
    }
    
    /*//////////////////////////////////////////////////////////////
                           ADMIN CONFIGURATION
    //////////////////////////////////////////////////////////////*/
    function testSetTreasury_Reverts_ZeroAddress() public {
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IVoting.AddressZero.selector));
        voting.setTreasury(address(0));
    }

    function testSetTreasury_EmitsEvent() public {
        address newTreasury = makeAddr("newTreasury");
        vm.prank(admin);
        vm.expectEmit();
        emit IVoting.TreasuryUpdated(newTreasury);
        voting.setTreasury(newTreasury);
    }

    function testSetPricePerVote_EmitsEvent() public {
        vm.prank(admin);
        vm.expectEmit();
        emit IVoting.PricePerVoteUpdated(bytes32(uint256(1)), bytes32(uint256(1)), bytes32(uint256(1)), 2 ether);
        voting.setPricePerVote(bytes32(uint256(1)), bytes32(uint256(1)), bytes32(uint256(1)), 2 ether);
    }

    function testOpenClosePoll_Emits() public {
        vm.prank(admin);
        vm.expectEmit();
        emit IVoting.PollOpened(bytes32(uint256(2)), bytes32(uint256(3)), bytes32(uint256(4)));
        voting.openPoll(bytes32(uint256(2)), bytes32(uint256(3)), bytes32(uint256(4)));

        vm.prank(admin);
        vm.expectEmit();
        emit IVoting.PollClosed(bytes32(uint256(2)), bytes32(uint256(3)), bytes32(uint256(4)));
        voting.closePoll(bytes32(uint256(2)), bytes32(uint256(3)), bytes32(uint256(4)));
    }

    function testSetPollOptions_BatchEnable() public {
        vm.startPrank(admin);
        voting.openPoll(bytes32(uint256(10)), bytes32(uint256(11)), bytes32(uint256(12)));
        bytes32[] memory options = new bytes32[](3);
        options[0] = bytes32(uint256(1)); options[1] = bytes32(uint256(2)); options[2] = bytes32(uint256(3));
        voting.setPollOptions(bytes32(uint256(10)), bytes32(uint256(11)), bytes32(uint256(12)), options, true);
        vm.stopPrank();

        assertTrue(voting.isOptionEnabled(bytes32(uint256(10)), bytes32(uint256(11)), bytes32(uint256(12)), bytes32(uint256(1))));
        assertTrue(voting.isOptionEnabled(bytes32(uint256(10)), bytes32(uint256(11)), bytes32(uint256(12)), bytes32(uint256(2))));
        assertTrue(voting.isOptionEnabled(bytes32(uint256(10)), bytes32(uint256(11)), bytes32(uint256(12)), bytes32(uint256(3))));
    }
    
    /*//////////////////////////////////////////////////////////////
                               UUPS UPGRADE
    //////////////////////////////////////////////////////////////*/
    function testUpgrade_Reverts_WhenUnauthorized() public {
        VotingV2 newImpl = new VotingV2();
        bytes32 adminRole = Voting(address(voting)).ADMIN_ROLE();

        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, adminRole));
        IUUPSUpgradableCaller(address(voting)).upgradeToAndCall(address(newImpl), "");
    }

    function testUpgrade_Succeeds_AsAdmin() public {
        VotingV2 newImpl = new VotingV2();

        vm.prank(admin);
        IUUPSUpgradableCaller(address(voting)).upgradeToAndCall(address(newImpl), "");

        // call through proxy using the new implementation
        uint256 v = VotingV2(address(voting)).version();
        assertEq(v, 2);
    }
}
