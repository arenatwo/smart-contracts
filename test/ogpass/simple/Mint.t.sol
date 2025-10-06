// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ATWOPassSimpleBase} from "./helpers/ATWOPassSimpleBase.t.sol";
import {IATWOOGPassSimple} from "src/interfaces/IATWOOGPassSimple.sol";

contract MintPassSimple is ATWOPassSimpleBase {
    
    function test_Airdrop_MintsSequentialTokenIds() public {
        vm.prank(admin);
        nft.airdropTo(user);
        vm.prank(admin);
        nft.airdropTo(user);
        assertEq(nft.ownerOf(1), user);
        assertEq(nft.ownerOf(2), user);
    }

    function test_MintTo_RevertWhenCallerNotMinter() public {
        bytes32 role = nft.MINTER_ROLE();
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSignature("AccessControlUnauthorizedAccount(address,bytes32)", user, role));
        nft.mintTo(user, 1);
    }

    function test_MintTo_RevertWhenToZero() public {
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassSimple.ZeroAddress.selector));
        nft.mintTo(address(0), 1);
    }

    function test_MintTo_RevertWhenQtyZero() public {
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassSimple.QuantityZero.selector));
        nft.mintTo(user, 0);
    }

    function test_MintTo_RevertWhenMaxSupplyExceeded() public {
        // Mint up to supply
        vm.startPrank(admin);
        nft.mintTo(user, 100);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassSimple.MaxSupplyExceeded.selector));
        nft.mintTo(user, 1);
        vm.stopPrank();
    }

    function test_MintTo_Succeeds_BatchMintsSequentialIds() public {
        vm.prank(admin);
        nft.mintTo(user, 3);
        assertEq(nft.ownerOf(1), user);
        assertEq(nft.ownerOf(2), user);
        assertEq(nft.ownerOf(3), user);
    }
}
