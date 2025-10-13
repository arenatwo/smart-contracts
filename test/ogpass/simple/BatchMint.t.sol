// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ATWOPassSimpleBase} from "./helpers/ATWOPassSimpleBase.t.sol";
import {IATWOOGPassSimple} from "src/interfaces/IATWOOGPassSimple.sol";

contract BatchMintPassSimple is ATWOPassSimpleBase {
    address internal user2 = address(0xC0C);
    address internal user3 = address(0xD0D);
    
    function setUp() public override {
        super.setUp();
        vm.deal(user2, 100 ether);
        vm.deal(user3, 100 ether);
    }
    
    function test_BatchAirdropTo_Success() public {
        address[] memory recipients = new address[](3);
        recipients[0] = user;
        recipients[1] = user2;
        recipients[2] = user3;
        
        vm.prank(admin);
        nft.batchAirdropTo(recipients);
        
        // Check token ownership
        assertEq(nft.ownerOf(1), user);
        assertEq(nft.ownerOf(2), user2);
        assertEq(nft.ownerOf(3), user3);
        
        // Check token counter
        assertEq(nft.tokenIdCounter(), 3);
    }
    
    function test_BatchAirdropTo_EmitsCorrectEvents() public {
        address[] memory recipients = new address[](2);
        recipients[0] = user;
        recipients[1] = user2;
        
        vm.prank(admin);
        vm.expectEmit(true, true, true, true);
        emit IATWOOGPassSimple.NFTMinted(user, 1, 1);
        vm.expectEmit(true, true, true, true);
        emit IATWOOGPassSimple.NFTMinted(user2, 2, 1);
        nft.batchAirdropTo(recipients);
    }
    
    function test_BatchAirdropTo_RevertWhenEmptyBatch() public {
        address[] memory recipients = new address[](0);
        
        vm.prank(admin);
        vm.expectRevert(IATWOOGPassSimple.EmptyBatch.selector);
        nft.batchAirdropTo(recipients);
    }
    
    function test_BatchAirdropTo_RevertWhenCallerNotMinter() public {
        address[] memory recipients = new address[](1);
        recipients[0] = user;
        
        bytes32 role = nft.MINTER_ROLE();
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSignature("AccessControlUnauthorizedAccount(address,bytes32)", user, role));
        nft.batchAirdropTo(recipients);
    }
    
    function test_BatchAirdropTo_RevertWhenToZero() public {
        address[] memory recipients = new address[](2);
        recipients[0] = user;
        recipients[1] = address(0);
        
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassSimple.ZeroAddress.selector));
        nft.batchAirdropTo(recipients);
    }
    
    function test_BatchAirdropTo_RevertWhenMaxSupplyExceeded() public {
        // Set max supply to 2
        vm.prank(admin);
        nft.setMaxSupply(2);
        
        address[] memory recipients = new address[](3);
        recipients[0] = user;
        recipients[1] = user2;
        recipients[2] = user3;
        
        vm.prank(admin);
        vm.expectRevert(IATWOOGPassSimple.MaxSupplyExceeded.selector);
        nft.batchAirdropTo(recipients);
    }
    
    function test_BatchAirdropTo_RevertWhenPaused() public {
        address[] memory recipients = new address[](1);
        recipients[0] = user;
        
        vm.prank(admin);
        nft.pause();
        
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSignature("EnforcedPause()"));
        nft.batchAirdropTo(recipients);
    }
    
    function test_BatchAirdropTo_LargeBatch() public {
        // Test with 47 recipients (as mentioned in the airdrop)
        address[] memory recipients = new address[](47);
        for (uint256 i = 0; i < 47; i++) {
            recipients[i] = address(uint160(1000 + i)); // Generate unique addresses
        }
        
        vm.prank(admin);
        nft.batchAirdropTo(recipients);
        
        // Check that all tokens were minted
        assertEq(nft.tokenIdCounter(), 47);
        
        // Check first and last token ownership
        assertEq(nft.ownerOf(1), address(uint160(1000)));
        assertEq(nft.ownerOf(47), address(uint160(1046)));
    }
}
