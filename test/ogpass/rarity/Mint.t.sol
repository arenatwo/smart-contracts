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

    function test_EstimateVRFCostWithGasPrice_RevertWhenQtyZero() public {
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.QuantityZero.selector));
        nft.estimateVRFCostWithGasPrice(0, 20 gwei);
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
        nft.rawFulfillRandomWords(1, words);
    }

    function test_Fulfill_RevertWhenInvalidRequest() public {
        // Call as wrapper but with non-pending request id
        uint256[] memory words = new uint256[](1);
        words[0] = 0;
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.InvalidRequest.selector));
        vm.prank(address(wrapper));
        nft.rawFulfillRandomWords(999, words);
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
        nft.rawFulfillRandomWords(rid, words);
    }

    function test_EstimateVRFCostWithGasPrice_SingleNFT() public view {
        uint256 quantity = 1;
        uint256 gasPrice = 20 gwei; // 20 gwei
        
        uint256 cost = nft.estimateVRFCostWithGasPrice(quantity, gasPrice);
        
        // Should be MOCK_COST_PER_REQUEST * 1 * (20 gwei / 1 gwei) = MOCK_COST_PER_REQUEST * 20
        uint256 expectedCost = MockVRFWrapper(payable(wrapper)).MOCK_COST_PER_REQUEST() * 20;
        assertEq(cost, expectedCost);
    }

    function test_EstimateVRFCostWithGasPrice_MultipleNFTs() public view {
        uint256 quantity = 5;
        uint256 gasPrice = 30 gwei; // 30 gwei
        
        uint256 cost = nft.estimateVRFCostWithGasPrice(quantity, gasPrice);
        
        // Should be MOCK_COST_PER_REQUEST * 5 * (30 gwei / 1 gwei) = MOCK_COST_PER_REQUEST * 150
        uint256 expectedCost = MockVRFWrapper(payable(wrapper)).MOCK_COST_PER_REQUEST() * 150;
        assertEq(cost, expectedCost);
    }

    function test_EstimateVRFCostWithGasPrice_BatchSizeExceeded() public {
        // Set max batch size to 3 for testing
        vm.prank(admin);
        nft.setVRFConfig(200000, 1, 3);
        
        uint256 quantity = 7; // Will require 3 + 3 + 1 batches
        uint256 gasPrice = 15 gwei; // 15 gwei
        
        uint256 cost = nft.estimateVRFCostWithGasPrice(quantity, gasPrice);
        
        // Should be MOCK_COST_PER_REQUEST * 7 * (15 gwei / 1 gwei) = MOCK_COST_PER_REQUEST * 105
        uint256 expectedCost = MockVRFWrapper(payable(wrapper)).MOCK_COST_PER_REQUEST() * 105;
        assertEq(cost, expectedCost);
    }

    function test_EstimateVRFCostWithGasPrice_ZeroGasPrice() public view {
        uint256 quantity = 2;
        uint256 gasPrice = 0; // Zero gas price
        
        uint256 cost = nft.estimateVRFCostWithGasPrice(quantity, gasPrice);
        
        // Should be MOCK_COST_PER_REQUEST * 2 * 1 (fallback factor) = MOCK_COST_PER_REQUEST * 2
        uint256 expectedCost = MockVRFWrapper(payable(wrapper)).MOCK_COST_PER_REQUEST() * 2;
        assertEq(cost, expectedCost);
    }

    function test_EstimateVRFCostWithGasPrice_CompareWithRegularEstimate() public view {
        uint256 quantity = 3;
        uint256 gasPrice = 25 gwei;
        
        uint256 costWithGasPrice = nft.estimateVRFCostWithGasPrice(quantity, gasPrice);
        uint256 regularCost = nft.estimateVRFCost(quantity);
        
        // Cost with gas price should be higher due to gas price factor
        assertTrue(costWithGasPrice > regularCost);
        
        // Verify the ratio matches expected gas price factor
        uint256 expectedRatio = gasPrice / 1e9; // 25
        uint256 actualRatio = costWithGasPrice / regularCost;
        assertEq(actualRatio, expectedRatio);
    }

    function test_EstimateVRFCostWithGasPrice_ChampionPass_NotAffected() public view {
        // Champion pass doesn't use VRF, so this test is mainly for completeness
        // We'll test that the function works even though Champion doesn't need VRF
        uint256 quantity = 1;
        uint256 gasPrice = 30 gwei;
        
        // This should work without errors even though Champion doesn't use VRF
        uint256 cost = nft.estimateVRFCostWithGasPrice(quantity, gasPrice);
        
        // The cost should be calculated normally (though Champion doesn't actually use VRF)
        assertTrue(cost > 0);
    }
}

