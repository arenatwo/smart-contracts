// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ATWOOGPassRarityBase} from "./helpers/ATWOOGPassRarityBase.t.sol";
import {IATWOOGPassRarity} from "src/interfaces/IATWOOGPassRarity.sol";
import {ATWOOGPassRarity} from "src/contracts/ATWOOGPassRarity.sol";

contract BatchMintPassRarity is ATWOOGPassRarityBase {
    address internal buyer2 = address(0xC0C);
    address internal buyer3 = address(0xD0D);
    
    function setUp() public override {
        super.setUp();
        vm.deal(buyer2, 100 ether);
        vm.deal(buyer3, 100 ether);
    }
    
    function test_BatchAirdropTo_Success() public {
        address[] memory recipients = new address[](3);
        recipients[0] = buyer;
        recipients[1] = buyer2;
        recipients[2] = buyer3;
        
        uint8[] memory rarities = new uint8[](3);
        rarities[0] = 0; // Rookie
        rarities[1] = 2; // Rare
        rarities[2] = 3; // Legendary
        
        vm.prank(admin);
        nft.batchAirdropTo(recipients, rarities);
        
        // Check token ownership
        assertEq(nft.ownerOf(1), buyer);
        assertEq(nft.ownerOf(2), buyer2);
        assertEq(nft.ownerOf(3), buyer3);
        
        // Check rarities
        assertEq(uint256(nft.tokenRarity(1)), 0); // Rookie
        assertEq(uint256(nft.tokenRarity(2)), 2); // Rare
        assertEq(uint256(nft.tokenRarity(3)), 3); // Legendary
        
        // Check token counter
        assertEq(nft.tokenIdCounter(), 3);
    }
    
    function test_BatchAirdropTo_EmitsCorrectEvents() public {
        address[] memory recipients = new address[](2);
        recipients[0] = buyer;
        recipients[1] = buyer2;
        
        uint8[] memory rarities = new uint8[](2);
        rarities[0] = 1; // Common
        rarities[1] = 2; // Rare
        
        vm.prank(admin);
        vm.expectEmit(true, true, true, true);
        emit IATWOOGPassRarity.RarityAssigned(1, IATWOOGPassRarity.Rarity.COMMON);
        vm.expectEmit(true, true, true, true);
        emit IATWOOGPassRarity.NFTMinted(buyer, 1, 1);
        vm.expectEmit(true, true, true, true);
        emit IATWOOGPassRarity.RarityAssigned(2, IATWOOGPassRarity.Rarity.RARE);
        vm.expectEmit(true, true, true, true);
        emit IATWOOGPassRarity.NFTMinted(buyer2, 2, 1);
        nft.batchAirdropTo(recipients, rarities);
    }
    
    function test_BatchAirdropTo_RevertWhenEmptyBatch() public {
        address[] memory recipients = new address[](0);
        uint8[] memory rarities = new uint8[](0);
        
        vm.prank(admin);
        vm.expectRevert(IATWOOGPassRarity.EmptyBatch.selector);
        nft.batchAirdropTo(recipients, rarities);
    }
    
    function test_BatchAirdropTo_RevertWhenArraysLengthMismatch() public {
        address[] memory recipients = new address[](2);
        recipients[0] = buyer;
        recipients[1] = buyer2;
        
        uint8[] memory rarities = new uint8[](1);
        rarities[0] = 0;
        
        vm.prank(admin);
        vm.expectRevert(IATWOOGPassRarity.ArraysLengthMismatch.selector);
        nft.batchAirdropTo(recipients, rarities);
    }
    
    function test_BatchAirdropTo_RevertWhenCallerNotMinter() public {
        address[] memory recipients = new address[](1);
        recipients[0] = buyer;
        
        uint8[] memory rarities = new uint8[](1);
        rarities[0] = 0;
        
        bytes32 role = nft.MINTER_ROLE();
        vm.prank(buyer);
        vm.expectRevert(abi.encodeWithSignature("AccessControlUnauthorizedAccount(address,bytes32)", buyer, role));
        nft.batchAirdropTo(recipients, rarities);
    }
    
    function test_BatchAirdropTo_RevertWhenToZero() public {
        address[] memory recipients = new address[](2);
        recipients[0] = buyer;
        recipients[1] = address(0);
        
        uint8[] memory rarities = new uint8[](2);
        rarities[0] = 0;
        rarities[1] = 1;
        
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.ZeroAddress.selector));
        nft.batchAirdropTo(recipients, rarities);
    }
    
    function test_BatchAirdropTo_RevertWhenInvalidRarity() public {
        address[] memory recipients = new address[](1);
        recipients[0] = buyer;
        
        uint8[] memory rarities = new uint8[](1);
        rarities[0] = 4; // Invalid rarity (only 0-3 are valid)
        
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.BadThresholds.selector));
        nft.batchAirdropTo(recipients, rarities);
    }
    
    function test_BatchAirdropTo_RevertWhenMaxSupplyExceeded() public {
        // Set max supply to 2
        vm.prank(admin);
        nft.setMaxSupply(2);
        
        address[] memory recipients = new address[](3);
        recipients[0] = buyer;
        recipients[1] = buyer2;
        recipients[2] = buyer3;
        
        uint8[] memory rarities = new uint8[](3);
        rarities[0] = 0;
        rarities[1] = 1;
        rarities[2] = 2;
        
        vm.prank(admin);
        vm.expectRevert(IATWOOGPassRarity.MaxSupplyExceeded.selector);
        nft.batchAirdropTo(recipients, rarities);
    }
    
    function test_BatchAirdropTo_RevertWhenPaused() public {
        address[] memory recipients = new address[](1);
        recipients[0] = buyer;
        
        uint8[] memory rarities = new uint8[](1);
        rarities[0] = 0;
        
        vm.prank(admin);
        nft.pause();
        
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSignature("EnforcedPause()"));
        nft.batchAirdropTo(recipients, rarities);
    }
    
    function test_BatchAirdropTo_LargeBatch() public {
        // Test with 43 recipients (8 Pro + 35 Rookie as mentioned in the airdrop)
        address[] memory recipients = new address[](43);
        uint8[] memory rarities = new uint8[](43);
        
        for (uint256 i = 0; i < 43; i++) {
            recipients[i] = address(uint160(1000 + i)); // Generate unique addresses
            if (i < 8) {
                rarities[i] = 2; // Pro (Rare)
            } else {
                rarities[i] = 0; // Rookie
            }
        }
        
        vm.prank(admin);
        nft.batchAirdropTo(recipients, rarities);
        
        // Check that all tokens were minted
        assertEq(nft.tokenIdCounter(), 43);
        
        // Check first and last token ownership
        assertEq(nft.ownerOf(1), address(uint160(1000)));
        assertEq(nft.ownerOf(43), address(uint160(1042)));
        
        // Check some rarities
        assertEq(uint256(nft.tokenRarity(1)), 2); // First Pro
        assertEq(uint256(nft.tokenRarity(8)), 2); // Last Pro
        assertEq(uint256(nft.tokenRarity(9)), 0); // First Rookie
        assertEq(uint256(nft.tokenRarity(43)), 0); // Last Rookie
    }
    
    function test_BatchAirdropTo_AllRarities() public {
        address[] memory recipients = new address[](4);
        recipients[0] = buyer;
        recipients[1] = buyer2;
        recipients[2] = buyer3;
        recipients[3] = address(0x123);
        
        uint8[] memory rarities = new uint8[](4);
        rarities[0] = 0; // Rookie
        rarities[1] = 1; // Common
        rarities[2] = 2; // Rare
        rarities[3] = 3; // Legendary
        
        vm.prank(admin);
        nft.batchAirdropTo(recipients, rarities);
        
        // Check all rarities
        assertEq(uint256(nft.tokenRarity(1)), 0); // Rookie
        assertEq(uint256(nft.tokenRarity(2)), 1); // Common
        assertEq(uint256(nft.tokenRarity(3)), 2); // Rare
        assertEq(uint256(nft.tokenRarity(4)), 3); // Legendary
    }
}
