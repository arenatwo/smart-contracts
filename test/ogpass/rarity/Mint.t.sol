// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ATWOOGPassRarityBase} from "./helpers/ATWOOGPassRarityBase.t.sol";
import {IATWOOGPassRarity} from "src/interfaces/IATWOOGPassRarity.sol";
import {ATWOOGPassRarity} from "src/contracts/ATWOOGPassRarity.sol";
import {MockVRFWrapper} from "test/mocks/MockVRFWrapper.sol";

contract RevertingMinter {
    ATWOOGPassRarity public immutable nft;
    constructor(ATWOOGPassRarity _nft) { nft = _nft; }
    function doMint(address to, uint256 qty) external payable {
        nft.mintTo{value: msg.value}(to, qty);
    }
    receive() external payable { revert(); }
}

contract Mint is ATWOOGPassRarityBase {
    
    /*//////////////////////////////////////////////////////////////
                             NEGATIVE PATHS
    //////////////////////////////////////////////////////////////*/

    function test_Mint_RevertWhenToZero() public {
        grantMinter(admin);
        uint256 fee = nft.estimateVRFCost(1);
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.ZeroAddress.selector));
        nft.mintTo{value: fee}(address(0), 1);
    }

    function test_Mint_RevertWhenQtyZero() public {
        grantMinter(admin);
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.QuantityZero.selector));
        nft.mintTo{value: 0}(buyer, 0);
    }

    function test_Mint_RevertWhenInsufficientFee() public {
        grantMinter(admin);
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.InsufficientVrfFee.selector));
        nft.mintTo{value: 0}(buyer, 1);
    }

    function test_Mint_RevertWhenMaxSupplyExceeded() public {
        // Set VRF cost to 0 to simplify
        setWrapperPrice(0);
        grantMinter(admin);
        // Fill to max supply (100)
        vm.prank(admin);
        nft.mintTo{value: 0}(buyer, 100);
        // Next mint exceeds
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.MaxSupplyExceeded.selector));
        nft.mintTo{value: 0}(buyer, 1);
    }

    function test_Mint_RevertWhenRefundFailed() public {
        // Deploy helper that reverts on receiving refund
        RevertingMinter rm = new RevertingMinter(ATWOOGPassRarity(address(nft)));
        grantMinter(address(rm));
        // Ensure wrapper price > 0 so refund path is hit with extra value
        setWrapperPrice(1 ether);
        uint256 fee = nft.estimateVRFCost(1);
        vm.deal(address(rm), fee + 1 wei);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.RefundFailed.selector));
        rm.doMint{value: fee + 1 wei}(buyer, 1);
    }

    function test_EstimateVRFCost_RevertWhenQtyZero() public {
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.QuantityZero.selector));
        nft.estimateVRFCost(0);
    }

    /*//////////////////////////////////////////////////////////////
                              POSITIVE PATHS
    //////////////////////////////////////////////////////////////*/

    function test_Mint_AssignsRarity_Succeeds() public {
        grantMinter(admin);
        uint256 qty = 3;
        uint256 fee = nft.estimateVRFCost(qty);
        vm.prank(admin);
        nft.mintTo{value: fee}(buyer, qty);
        uint256 rid = MockVRFWrapper(payable(wrapper)).lastRequestId();
        vm.prank(admin);
        MockVRFWrapper(payable(wrapper)).fulfill(rid, uint32(qty));
        // Assert: each token got a non-NONE rarity
        for (uint256 i = 1; i <= qty; i++) {
            uint8 r = uint8(nft.tokenRarity(i));
            assertTrue(r != uint8(IATWOOGPassRarity.Rarity.NONE));
        }
    }

    function test_Fulfill_AssignsCommon() public {
        grantMinter(admin);
        setWrapperPrice(0);
        vm.prank(admin);
        MockVRFWrapper(payable(wrapper)).setNextCommon();
        vm.prank(admin);
        nft.mintTo{value: 0}(buyer, 1);
        vm.prank(admin);
        MockVRFWrapper(payable(wrapper)).fulfillLast();
        assertEq(uint8(nft.tokenRarity(1)), uint8(IATWOOGPassRarity.Rarity.COMMON));
    }

    function test_Fulfill_AssignsRare() public {
        grantMinter(admin);
        setWrapperPrice(0);
        vm.prank(admin);
        MockVRFWrapper(payable(wrapper)).setNextRare();
        vm.prank(admin);
        nft.mintTo{value: 0}(buyer, 1);
        vm.prank(admin);
        MockVRFWrapper(payable(wrapper)).fulfillLast();
        assertEq(uint8(nft.tokenRarity(1)), uint8(IATWOOGPassRarity.Rarity.RARE));
    }

    function test_Fulfill_AssignsLegendary() public {
        grantMinter(admin);
        setWrapperPrice(0);
        // set next callback words base to 0
        vm.prank(admin);
        MockVRFWrapper(payable(wrapper)).setNextLegendary();
        vm.prank(admin);
        nft.mintTo{value: 0}(buyer, 1);
        vm.prank(admin);
        MockVRFWrapper(payable(wrapper)).fulfillLast();
        assertEq(uint8(nft.tokenRarity(1)), uint8(IATWOOGPassRarity.Rarity.LEGENDARY));
    }

    function test_Fulfill_RevertWhenCalledByNonWrapper() public {
        uint256[] memory words = new uint256[](1);
        words[0] = 0;
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.OnlyWrapper.selector));
        vm.prank(address(0xBEEF));
        nft.fulfillRandomWords(1, words);
    }

    function test_Fulfill_RevertWhenInvalidRequest() public {
        // Call as wrapper but with non-pending request id
        uint256[] memory words = new uint256[](1);
        words[0] = 0;
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.InvalidRequest.selector));
        vm.prank(address(wrapper));
        nft.fulfillRandomWords(999, words);
    }

    function test_Fulfill_RevertWhenInsufficientWords() public {
        // Prepare a pending request of quantity 2
        grantMinter(admin);
        setWrapperPrice(0);
        vm.prank(admin);
        nft.mintTo{value: 0}(buyer, 2);
        uint256 rid = MockVRFWrapper(payable(wrapper)).lastRequestId();
        // Provide fewer words than required
        uint256[] memory words = new uint256[](1);
        words[0] = 0;
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.InsufficientWords.selector));
        vm.prank(address(wrapper));
        nft.fulfillRandomWords(rid, words);
    }
}

