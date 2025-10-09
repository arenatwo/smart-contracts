// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ATWOPassSimpleBase, ATWOPassSimpleV2, IUUPSUpgradableCallerSimple} from "./helpers/ATWOPassSimpleBase.t.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {ATWOOGPassSimple} from "src/contracts/ATWOOGPassSimple.sol";
import {IATWOOGPassSimple} from "src/interfaces/IATWOOGPassSimple.sol";

contract AdminPassSimple is ATWOPassSimpleBase {
    
    /*//////////////////////////////////////////////////////////////
                               INITIALIZE
    //////////////////////////////////////////////////////////////*/

    function test_Initialize_Reverts_ZeroAddress() public {
        ATWOOGPassSimple impl = new ATWOOGPassSimple();
        bytes memory initData = abi.encodeCall(ATWOOGPassSimple.initialize, ("ATWO Pass Simple", "ATWOPS", 100, address(0)));
        vm.expectRevert(IATWOOGPassSimple.ZeroAddress.selector);
        new ERC1967Proxy(address(impl), initData);
    }
    error AccessControlUnauthorizedAccount(address account, bytes32 role);

    /*//////////////////////////////////////////////////////////////
                                 PAUSE
    //////////////////////////////////////////////////////////////*/

    function test_Pause_RevertWhenCallerNotPauser() public {
        bytes32 roleId = nft.PAUSER_ROLE();
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, roleId));
        nft.pause();
    }

    function test_Pause_SucceedsForPauser() public {
        vm.prank(admin);
        nft.pause();
        assertTrue(nft.paused());
    }

    /*//////////////////////////////////////////////////////////////
                                UNPAUSE
    //////////////////////////////////////////////////////////////*/


    function test_Unpause_RevertWhenCallerNotUnpauser() public {
        vm.prank(admin);
        nft.pause();
        bytes32 roleId = nft.UNPAUSER_ROLE();
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, roleId));
        nft.unpause();
    }

    function test_Unpause_SucceedsForUnpauser() public {
        vm.prank(admin);
        nft.pause();
        vm.prank(admin);
        nft.unpause();
        assertFalse(nft.paused());
    }

    /*//////////////////////////////////////////////////////////////
                              SET BASE URI
    //////////////////////////////////////////////////////////////*/

    function test_SetBaseURI_RevertWhenCallerNotAdmin() public {
        bytes32 adminRole = nft.ADMIN_ROLE();
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, adminRole));
        nft.setBaseURI("https://example.com/");
    }

    function test_SetBaseURI_Succeeds() public {
        string memory newURI = "https://example.com/metadata/";
        vm.prank(admin);
        nft.setBaseURI(newURI);
        assertEq(nft.baseTokenURI(), newURI);
    }

    function test_SetBaseURI_UpdatesTokenURI() public {
        string memory newURI = "https://example.com/metadata/";
        vm.prank(admin);
        nft.setBaseURI(newURI);
        
        // Mint a token to test tokenURI
        vm.prank(admin);
        nft.airdropTo(user);
        
        assertEq(nft.tokenURI(1), newURI);
    }

    function test_TokenURI_ReturnsBaseURI() public {
        string memory baseURI = "https://test.com/";
        vm.prank(admin);
        nft.setBaseURI(baseURI);
        
        // Mint a token
        vm.prank(admin);
        nft.airdropTo(user);
        
        // Check tokenURI returns the base URI
        assertEq(nft.tokenURI(1), baseURI);
    }

    /*//////////////////////////////////////////////////////////////
                                AIRDROP
    //////////////////////////////////////////////////////////////*/

    function test_Airdrop_RevertWhenCallerNotAdmin() public {
        bytes32 adminRole = nft.ADMIN_ROLE();
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, adminRole));
        nft.airdropTo(user);
    }

    function test_Airdrop_RevertWhenToZero() public {
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassSimple.ZeroAddress.selector));
        nft.airdropTo(address(0));
    }

    function test_Airdrop_Succeeds() public {
        vm.prank(admin);
        nft.airdropTo(user);
        // tokenId 1 should exist; basic sanity via ownerOf
        assertEq(nft.ownerOf(1), user);
    }

    function test_Airdrop_RevertWhenMaxSupplyExceeded() public {
        // Mint up to supply
        for (uint256 i = 0; i < 100; i++) {
            vm.prank(admin);
            nft.airdropTo(user);
        }
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassSimple.MaxSupplyExceeded.selector));
        nft.airdropTo(user);
    }

    /*//////////////////////////////////////////////////////////////
                               VIEWS
    //////////////////////////////////////////////////////////////*/

    function test_SupportsInterface_ReturnsTrueForKnown() public view {
        // ERC165
        assertTrue(nft.supportsInterface(0x01ffc9a7));
        // IERC721 interface id = 0x80ac58cd
        assertTrue(nft.supportsInterface(0x80ac58cd));
        // IAccessControl interface id = 0x7965db0b
        assertTrue(nft.supportsInterface(0x7965db0b));
    }

    /*//////////////////////////////////////////////////////////////
                                UUPS
    //////////////////////////////////////////////////////////////*/

    function test_Upgrade_Reverts_WhenUnauthorized() public {
        ATWOPassSimpleV2 newImpl = new ATWOPassSimpleV2();
        bytes32 adminRole = nft.ADMIN_ROLE();
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, adminRole));
        IUUPSUpgradableCallerSimple(address(nft)).upgradeToAndCall(address(newImpl), "");
    }

    function test_Upgrade_Succeeds_AsAdmin() public {
        ATWOPassSimpleV2 newImpl = new ATWOPassSimpleV2();
        vm.prank(admin);
        IUUPSUpgradableCallerSimple(address(nft)).upgradeToAndCall(address(newImpl), "");
        uint256 v = ATWOPassSimpleV2(address(nft)).version();
        assertEq(v, 2);
    }

    /*//////////////////////////////////////////////////////////////
                              SET MAX SUPPLY
    //////////////////////////////////////////////////////////////*/

    function test_SetMaxSupply_Reverts_WhenNotAdmin() public {
        bytes32 adminRole = nft.ADMIN_ROLE();
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, adminRole));
        nft.setMaxSupply(500);
    }

    function test_SetMaxSupply_Succeeds_AsAdmin() public {
        uint256 newMaxSupply = 500;
        uint256 oldMaxSupply = nft.maxSupply();
        
        vm.prank(admin);
        nft.setMaxSupply(newMaxSupply);
        
        assertEq(nft.maxSupply(), newMaxSupply);
        assertTrue(newMaxSupply != oldMaxSupply);
    }

    function test_SetMaxSupply_EmitsEvent() public {
        uint256 newMaxSupply = 750;
        
        vm.expectEmit(true, false, false, true);
        emit IATWOOGPassSimple.MaxSupplyUpdated(newMaxSupply);
        
        vm.prank(admin);
        nft.setMaxSupply(newMaxSupply);
    }

    function test_SetMaxSupply_CanSetToZero() public {
        vm.prank(admin);
        nft.setMaxSupply(0);
        
        assertEq(nft.maxSupply(), 0);
    }

    function test_SetMaxSupply_CanIncreaseSupply() public {
        uint256 currentSupply = nft.maxSupply();
        uint256 newSupply = currentSupply + 1000;
        
        vm.prank(admin);
        nft.setMaxSupply(newSupply);
        
        assertEq(nft.maxSupply(), newSupply);
    }
}
