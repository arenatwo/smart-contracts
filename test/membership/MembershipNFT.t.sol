// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {MembershipNFT} from "../../src/contracts/MembershipNFT.sol";

contract MembershipNFTTest is Test {
    MembershipNFT private nft;
    address private owner;
    address private minter;
    address private user;

    function setUp() public {
        owner = makeAddr("owner");
        minter = owner; // constructor grants ADMIN_ROLE and MINTER_ROLE to deployer
        user = makeAddr("user");

        vm.prank(owner);
        nft = new MembershipNFT("Membership", "MEM");
    }

    function testSetBaseUriEmitsEvent() public {
        string memory newBase = "ipfs://base/";

        vm.prank(owner);
        vm.expectEmit(false, false, false, true, address(nft));
        emit MembershipNFT.BaseUriUpdated(newBase);

        nft.setBaseUri(newBase);
    }

    function testTokenURIConcatenation() public {
        // set base URI
        string memory newBase = "ipfs://metadata/";
        vm.prank(owner);
        nft.setBaseUri(newBase);

        // mint membership to user via MINTER_ROLE (owner has it by default)
        vm.prank(minter);
        nft.mintMembership(user);

        // tokenId starts at 1
        string memory uri = nft.tokenURI(1);
        assertEq(uri, string.concat(newBase, "1"));
    }

    function testSupportsInterface() public view {
        // ERC165
        assertTrue(nft.supportsInterface(0x01ffc9a7));
        // ERC721
        assertTrue(nft.supportsInterface(0x80ac58cd));
        // AccessControl
        assertTrue(nft.supportsInterface(0x7965db0b));
        // random interface should be false
        assertFalse(nft.supportsInterface(0xffffffff));
    }
}


