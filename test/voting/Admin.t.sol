// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ATWOVotingBaseTest} from "./helpers/ATWOVotingBase.t.sol";
import {ATWOVoting} from "../../src/contracts/ATWOVoting.sol";
import {IATWOVoting} from "../../src/interfaces/IATWOVoting.sol";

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
}
