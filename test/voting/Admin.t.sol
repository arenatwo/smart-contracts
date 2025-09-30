// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {VotingBaseTest} from "./helpers/VotingBase.t.sol";
import {Voting} from "../../src/contracts/Voting.sol";
import {IVoting} from "../../src/interfaces/IVoting.sol";

interface IUUPSUpgradableCaller {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

contract VotingV2 is Voting {
    function version() external pure returns (uint256) { return 2; }
}

contract VotingAdminTest is VotingBaseTest {

    // Mirror OZ AccessControl custom error for precise revert matching (account, role)
    error AccessControlUnauthorizedAccount(address account, bytes32 role);

    /*//////////////////////////////////////////////////////////////
                               PAUSABLE
    //////////////////////////////////////////////////////////////*/

    function test_Pause_RevertWhenCallerNotPauser() public {
        bytes32 pauserRole = Voting(address(voting)).PAUSER_ROLE();
        vm.startPrank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, pauserRole));
        voting.pause();
        vm.stopPrank();
    }

    function test_Pause_SucceedsForPauser() public {
        assertFalse(voting.paused());
        vm.prank(admin);
        voting.pause();
        assertTrue(voting.paused());
    }

    function test_Unpause_RevertWhenCallerNotUnpauser() public {
        vm.prank(admin);
        voting.pause();
        assertTrue(voting.paused());
        bytes32 unpauserRole = Voting(address(voting)).UNPAUSER_ROLE();
        vm.startPrank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, unpauserRole));
        voting.unpause();
        vm.stopPrank();
    }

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

    function test_SetTreasury_Reverts_ZeroAddress() public {
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IVoting.AddressZero.selector));
        voting.setTreasury(address(0));
    }

    function test_SetTreasury_EmitsEvent() public {
        address newTreasury = makeAddr("newTreasury");
        vm.prank(admin);
        vm.expectEmit();
        emit IVoting.TreasuryUpdated(newTreasury);
        voting.setTreasury(newTreasury);
    }

    function test_SetPricePerVote_EmitsEvent() public {
        vm.prank(admin);
        vm.expectEmit();
        emit IVoting.PricePerVoteUpdated(bytes32(uint256(1)), bytes32(uint256(1)), bytes32(uint256(1)), 2 ether);
        voting.setPricePerVote(bytes32(uint256(1)), bytes32(uint256(1)), bytes32(uint256(1)), 2 ether);
    }

    function test_OpenCloseQuestion_Emits() public {
        vm.prank(admin);
        vm.expectEmit();
        emit IVoting.QuestionOpened(bytes32(uint256(2)), bytes32(uint256(3)), bytes32(uint256(4)));
        voting.openQuestion(bytes32(uint256(2)), bytes32(uint256(3)), bytes32(uint256(4)));

        vm.prank(admin);
        vm.expectEmit();
        emit IVoting.QuestionClosed(bytes32(uint256(2)), bytes32(uint256(3)), bytes32(uint256(4)));
        voting.closeQuestion(bytes32(uint256(2)), bytes32(uint256(3)), bytes32(uint256(4)));
    }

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
    
    function test_Upgrade_Reverts_WhenUnauthorized() public {
        VotingV2 newImpl = new VotingV2();
        bytes32 adminRole = Voting(address(voting)).ADMIN_ROLE();

        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, adminRole));
        IUUPSUpgradableCaller(address(voting)).upgradeToAndCall(address(newImpl), "");
    }

    function test_Upgrade_Succeeds_AsAdmin() public {
        VotingV2 newImpl = new VotingV2();

        vm.prank(admin);
        IUUPSUpgradableCaller(address(voting)).upgradeToAndCall(address(newImpl), "");

        // call through proxy using the new implementation
        uint256 v = VotingV2(address(voting)).version();
        assertEq(v, 2);
    }
}
