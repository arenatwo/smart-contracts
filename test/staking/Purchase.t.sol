// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {StakingBaseTest, StableMock} from "./helpers/StakingBase.t.sol";
import {IStaking} from "../../src/interfaces/IStaking.sol";
import {Staking} from "../../src/contracts/Staking.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract StakingPurchaseTest is StakingBaseTest {
    
    /*//////////////////////////////////////////////////////////////
                           NEGATIVE TESTS
    //////////////////////////////////////////////////////////////*/
    
    // Purchase reverts if membership NFT not configured
    function testPurchase_Reverts_MissingPrereqs() public {
        // Act + Assert
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(IStaking.MembershipNftNotSet.selector, bytes32(uint256(2)), bytes32(uint256(2))));
        stakingContract.purchaseMembership(bytes32(uint256(2)), bytes32(uint256(2)));
    }

    // Purchase reverts if caller already has membership
    function testPurchase_Reverts_AlreadyMember() public {
        // Arrange
        uint256 fId = 7; uint256 tId = 7;
        vm.prank(owner);
        stakingContract.setMembershipNft(bytes32(fId), bytes32(tId), address(membershipNft));
        vm.prank(owner);
        membershipNft.mintMembership(user1);

        // Act + Assert
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(IStaking.AlreadyMember.selector, user1, bytes32(fId), bytes32(tId)));
        stakingContract.purchaseMembership(bytes32(fId), bytes32(tId));
    }

    // Purchase reverts if stable token is not configured
    function testPurchase_Reverts_StableTokenNotSet() public {
        // Arrange: deploy a fresh staking with stableToken unset (zero address)
        uint256 fId = 3; uint256 tId = 3;
        Staking impl = new Staking();
        bytes memory initData = abi.encodeCall(Staking.initialize, (address(token), address(0), owner));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        Staking staking2 = Staking(address(proxy));

        vm.prank(owner);
        staking2.setMembershipNft(bytes32(fId), bytes32(tId), address(membershipNft));
        vm.prank(owner);
        staking2.setFranchiseTreasury(bytes32(fId), owner);
        vm.prank(owner);
        staking2.setMembershipPriceStable(50 ether);

        // Act + Assert
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(IStaking.StableTokenNotSet.selector));
        staking2.purchaseMembership(bytes32(fId), bytes32(tId));
    }

    // Purchase reverts if membership price is zero
    function testPurchase_Reverts_MembershipPriceNotSet() public {
        // Arrange
        uint256 fId = 4; uint256 tId = 4;
        vm.prank(owner);
        stakingContract.setMembershipNft(bytes32(fId), bytes32(tId), address(membershipNft));
        vm.prank(owner);
        stakingContract.setFranchiseTreasury(bytes32(fId), owner);
        vm.prank(owner);
        stakingContract.setMembershipPriceStable(0);

        // Act + Assert
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(IStaking.MembershipPriceNotSet.selector));
        stakingContract.purchaseMembership(bytes32(fId), bytes32(tId));
    }

    // Purchase reverts if franchise treasury is not set
    function testPurchase_Reverts_TreasuryNotSet() public {
        // Arrange
        uint256 fId = 5; uint256 tId = 5;
        vm.prank(owner);
        stakingContract.setMembershipNft(bytes32(fId), bytes32(tId), address(membershipNft));
        vm.prank(owner);
        stakingContract.setMembershipPriceStable(50 ether);

        // Act + Assert
        vm.prank(user1);
        vm.expectRevert(abi.encodeWithSelector(IStaking.TreasuryNotSet.selector, bytes32(fId)));
        stakingContract.purchaseMembership(bytes32(fId), bytes32(tId));
    }

    // ----------------------------------------------------------------
    // Positive tests
    // ----------------------------------------------------------------

    // Purchase membership transfers stable token to treasury and mints NFT
    function testPurchase_Succeeds_TransfersAndMints() public {
        // Arrange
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

        // Act
        vm.prank(user1);
        stakingContract.purchaseMembership(bytes32(fId), bytes32(tId));

        // Assert
        assertEq(membershipNft.balanceOf(user1), 1);
        assertEq(stable.balanceOf(owner), ownerBefore + price);
        assertEq(stable.balanceOf(user1), userBefore - price);
    }
}


