// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ATWODistributorBaseTest} from "./helpers/ATWODistributorBase.t.sol";
import {IATWODistributor} from "../../src/interfaces/IATWODistributor.sol";

contract ATWODistributorClaimTest is ATWODistributorBaseTest {
    
    /*//////////////////////////////////////////////////////////////
                             NEGATIVE TESTS
    //////////////////////////////////////////////////////////////*/

    // Claim reverts before TGE
    function test_Claim_Reverts_BeforeTGE() public {
        vm.expectRevert(abi.encodeWithSelector(IATWODistributor.NotTGE.selector, uint64(block.timestamp), uint64(0)));
        distributor.claim();
    }

    // Claim reverts when paused
    function test_Claim_Reverts_WhenPaused() public {
        vm.startPrank(admin);
        atwo.approve(address(distributor), 1_000e18);
        distributor.seed(1_000e18);
        distributor.setTgeTimestamp(uint64(block.timestamp));
        distributor.pause();
        vm.stopPrank();

        vm.expectRevert(bytes4(keccak256("EnforcedPause()")));
        vm.prank(user);
        distributor.claim();
    }

    // Claim reverts when nothing to claim
    function test_Claim_Reverts_NothingToClaim() public {
        // No contribution made by user => claimable = 0
        vm.startPrank(admin);
        atwo.approve(address(distributor), 1_000e18);
        distributor.seed(1_000e18);
        distributor.setTgeTimestamp(uint64(block.timestamp));
        vm.stopPrank();

        vm.expectRevert(IATWODistributor.NothingToClaim.selector);
        vm.prank(user);
        distributor.claim();
    }

    /*//////////////////////////////////////////////////////////////
                             POSITIVE TESTS
    //////////////////////////////////////////////////////////////*/
    
    // Claim succeeds and transfers purchased ATWO to user
    function test_Claim_Succeeds() public {
        vm.startPrank(user);
        usdt.approve(address(presale), 400e18);
        // contribute via presale interface
        (bool ok1, ) = address(presale).call(abi.encodeWithSignature("contributeToken(address,uint256)", address(usdt), 400e18));
        require(ok1, "contribute fail");
        vm.stopPrank();

        vm.startPrank(admin);
        atwo.approve(address(distributor), 1_000e18);
        distributor.seed(1_000e18);
        distributor.setTgeTimestamp(uint64(block.timestamp));
        vm.stopPrank();

        uint256 beforeBal = atwo.balanceOf(user);
        vm.prank(user);
        distributor.claim();
        uint256 afterBal = atwo.balanceOf(user);
        assertEq(afterBal - beforeBal, 400e18);
    }

    /*//////////////////////////////////////////////////////////////
                               VIEWS
    //////////////////////////////////////////////////////////////*/

    // Claimable view returns expected values
    function test_Claimable_View_ReturnsExpected() public {
        // Initially zero
        assertEq(distributor.claimable(user), 0);

        // After contribution, before claim
        vm.startPrank(user);
        usdt.approve(address(presale), 250e18);
        (bool ok2, ) = address(presale).call(abi.encodeWithSignature("contributeToken(address,uint256)", address(usdt), 250e18));
        require(ok2, "contribute fail");
        vm.stopPrank();
        assertEq(distributor.claimable(user), 250e18);

        // After partial claim
        vm.startPrank(admin);
        atwo.approve(address(distributor), 1_000e18);
        distributor.seed(1_000e18);
        distributor.setTgeTimestamp(uint64(block.timestamp));
        vm.stopPrank();

        vm.prank(user);
        distributor.claim();
        assertEq(distributor.claimable(user), 0);
    }
}


