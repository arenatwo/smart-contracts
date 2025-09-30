// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {ATWOStaking} from "../../src/contracts/ATWOStaking.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {ATWOStakingBaseTest, StableMock} from "./helpers/ATWOStakingBase.t.sol";
import {IATWOStaking} from "../../src/interfaces/IATWOStaking.sol";

contract ATWOStakingPurchaseMembershipTest is ATWOStakingBaseTest {

    /*//////////////////////////////////////////////////////////////
                           NEGATIVE TESTS
    //////////////////////////////////////////////////////////////*/

    // Purchase reverts if membership NFT not configured
    function test_PurchaseMembership_Reverts_MissingPrereqs() public {
        // Act + Assert
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(IATWOStaking.MembershipNftNotSet.selector, bytes32(uint256(2)), bytes32(uint256(2))));
        stakingContract.purchaseMembership(bytes32(uint256(2)), bytes32(uint256(2)));
    }

    // Purchase reverts if caller already has membership
    function test_PurchaseMembership_Reverts_AlreadyMember() public {
        uint256 fId = 7; uint256 tId = 7;
        vm.prank(owner);
        stakingContract.setMembershipNft(bytes32(fId), bytes32(tId), address(membershipNft));
        vm.prank(owner);
        membershipNft.mintMembership(user1);

        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(IATWOStaking.AlreadyMember.selector, user1, bytes32(fId), bytes32(tId)));
        stakingContract.purchaseMembership(bytes32(fId), bytes32(tId));
    }

    // Purchase reverts if stable token is not configured
    function test_PurchaseMembership_Reverts_StableTokenNotSet() public {
        uint256 fId = 3; uint256 tId = 3;
        ATWOStaking impl = new ATWOStaking();
        bytes memory initData = abi.encodeCall(ATWOStaking.initialize, (address(token), address(0), owner));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        ATWOStaking staking2 = ATWOStaking(address(proxy));

        vm.prank(owner);
        staking2.setMembershipNft(bytes32(fId), bytes32(tId), address(membershipNft));
        vm.prank(owner);
        staking2.setFranchiseTreasury(bytes32(fId), owner);
        vm.prank(owner);
        staking2.setMembershipPriceStable(50 ether);

        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(IATWOStaking.StableTokenNotSet.selector));
        staking2.purchaseMembership(bytes32(fId), bytes32(tId));
    }

    // Purchase reverts if membership price is zero
    function test_PurchaseMembership_Reverts_MembershipPriceNotSet() public {
        uint256 fId = 4; uint256 tId = 4;
        vm.prank(owner);
        stakingContract.setMembershipNft(bytes32(fId), bytes32(tId), address(membershipNft));
        vm.prank(owner);
        stakingContract.setFranchiseTreasury(bytes32(fId), owner);
        vm.prank(owner);
        stakingContract.setMembershipPriceStable(0);

        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(IATWOStaking.MembershipPriceNotSet.selector));
        stakingContract.purchaseMembership(bytes32(fId), bytes32(tId));
    }

    // Purchase reverts if franchise treasury is not set
    function test_PurchaseMembership_Reverts_TreasuryNotSet() public {
        uint256 fId = 5; uint256 tId = 5;
        vm.prank(owner);
        stakingContract.setMembershipNft(bytes32(fId), bytes32(tId), address(membershipNft));
        vm.prank(owner);
        stakingContract.setMembershipPriceStable(50 ether);

        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(IATWOStaking.TreasuryNotSet.selector, bytes32(fId)));
        stakingContract.purchaseMembership(bytes32(fId), bytes32(tId));
    }

    /*//////////////////////////////////////////////////////////////
                           POSITIVE TESTS
    //////////////////////////////////////////////////////////////*/

    // Purchase membership transfers stable token to treasury and mints NFT
    function test_PurchaseMembership_Succeeds_TransfersAndMints() public {
        uint256 price = 25 * 10**18;
        uint256 fId = 8;
        uint256 tId = 8;
        vm.prank(owner);
        StableMock stable = new StableMock();
        vm.prank(owner);
        stakingContract.setMembershipNft(bytes32(fId), bytes32(tId), address(membershipNft));
        vm.prank(owner);
        stakingContract.setStableToken(address(stable));
        vm.prank(owner);
        stakingContract.setMembershipPriceStable(price);
        vm.prank(owner);
        stakingContract.setFranchiseTreasury(bytes32(fId), owner);
        stable.mint(user1, price);
        vm.prank(user1);
        stable.approve(address(stakingContract), price);
        uint256 ownerBefore = stable.balanceOf(owner);
        uint256 userBefore = stable.balanceOf(user1);

        vm.prank(user1);
        stakingContract.purchaseMembership(bytes32(fId), bytes32(tId));

        assertEq(membershipNft.balanceOf(user1), 1);
        assertEq(stable.balanceOf(owner), ownerBefore + price);
        assertEq(stable.balanceOf(user1), userBefore - price);
    }
}


