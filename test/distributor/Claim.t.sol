// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {DistributorBaseTest} from "./helpers/DistributorBase.t.sol";
import {IDistributor} from "../../src/interfaces/IDistributor.sol";

contract Distributor_External is DistributorBaseTest {
    
    /*//////////////////////////////////////////////////////////////
                             NEGATIVE TESTS
    //////////////////////////////////////////////////////////////*/

    function test_Claim_Reverts_BeforeTGE() public {
        vm.expectRevert(abi.encodeWithSelector(IDistributor.NotTGE.selector, uint64(block.timestamp), uint64(0)));
        distributor.claim();
    }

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

    function test_Claim_Reverts_NothingToClaim() public {
        // No contribution made by user => claimable = 0
        vm.startPrank(admin);
        atwo.approve(address(distributor), 1_000e18);
        distributor.seed(1_000e18);
        distributor.setTgeTimestamp(uint64(block.timestamp));
        vm.stopPrank();

        vm.expectRevert(IDistributor.NothingToClaim.selector);
        vm.prank(user);
        distributor.claim();
    }

    /*//////////////////////////////////////////////////////////////
                             POSITIVE TESTS
    //////////////////////////////////////////////////////////////*/
    
    function test_Claim_Succeeds() public {
        vm.startPrank(user);
        usdt.approve(address(presale), 400e18);
        presale.contributeToken(address(usdt), 400e18);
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

    function test_Claimable_View_ReturnsExpected() public {
        // Initially zero
        assertEq(distributor.claimable(user), 0);

        // After contribution, before claim
        vm.startPrank(user);
        usdt.approve(address(presale), 250e18);
        presale.contributeToken(address(usdt), 250e18);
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


