// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ATWOOGPassRarityBase} from "./helpers/ATWOOGPassRarityBase.t.sol";
import {IATWOOGPassRarity} from "src/interfaces/IATWOOGPassRarity.sol";
import {ATWOOGPassRarityV2} from "./helpers/ATWOOGPassRarityBase.t.sol";
import {IUUPSUpgradableCaller} from "./helpers/ATWOOGPassRarityBase.t.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {ATWOOGPassRarity} from "src/contracts/ATWOOGPassRarity.sol";

contract Admin is ATWOOGPassRarityBase {

    // Mirror OZ AccessControl custom error for revert matching
    error AccessControlUnauthorizedAccount(address account, bytes32 role);

    /*//////////////////////////////////////////////////////////////
                               INITIALIZE
    //////////////////////////////////////////////////////////////*/

    function test_Initialize_Reverts_ZeroAddress() public {
        ATWOOGPassRarity impl = new ATWOOGPassRarity();
        bytes memory initData = abi.encodeCall(ATWOOGPassRarity.initialize, ("ATWO OG Rarity", "ATWOR", address(0), 100, address(0)));
        vm.expectRevert(IATWOOGPassRarity.ZeroAddress.selector);
        new ERC1967Proxy(address(impl), initData);
    }

    /*//////////////////////////////////////////////////////////////
                                 PAUSE
    //////////////////////////////////////////////////////////////*/

    function test_Pause_RevertWhenCallerNotPauser() public {
        bytes32 roleId = nft.PAUSER_ROLE();
        vm.prank(buyer);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, buyer, roleId));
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
        vm.prank(buyer);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, buyer, roleId));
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
                               setRarityURI
    //////////////////////////////////////////////////////////////*/

    function test_SetRarityURI_EmitsEvent() public {
        vm.prank(admin);
        vm.expectEmit(false, false, false, true, address(nft));
        emit IATWOOGPassRarity.RarityURIUpdated(IATWOOGPassRarity.Rarity.LEGENDARY, "ipfs://legend");
        nft.setRarityURI(IATWOOGPassRarity.Rarity.LEGENDARY, "ipfs://legend");
    }

    /*//////////////////////////////////////////////////////////////
                           setRarityThresholds
    //////////////////////////////////////////////////////////////*/

    function test_SetRarityThresholds_RevertWhenLegendaryGErare() public {
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.BadThresholds.selector));
        nft.setRarityThresholds(30, 30);
    }

    function test_SetRarityThresholds_RevertWhenRareGT100() public {
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.BadThresholds.selector));
        nft.setRarityThresholds(10, 101);
    }

    function test_SetRarityThresholds_EmitsEvent() public {
        vm.prank(admin);
        vm.expectEmit(false, false, false, true, address(nft));
        emit IATWOOGPassRarity.RarityThresholdsUpdated(5, 25);
        nft.setRarityThresholds(5, 25);
    }

    /*//////////////////////////////////////////////////////////////
                                setVRFConfig
    //////////////////////////////////////////////////////////////*/

    function test_SetVRFConfig_RevertWhenGasTooLow() public {
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.InvalidGasLimit.selector));
        nft.setVRFConfig(100_000, 3, 10);
    }

    function test_SetVRFConfig_RevertWhenBatchZero() public {
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.BatchZero.selector));
        nft.setVRFConfig(300_000, 3, 0);
    }

    function test_SetVRFConfig_EmitsEvent() public {
        vm.prank(admin);
        vm.expectEmit(false, false, false, true, address(nft));
        emit IATWOOGPassRarity.VRFConfigUpdated(350_000, 3, 8);
        nft.setVRFConfig(350_000, 3, 8);
    }

    /*//////////////////////////////////////////////////////////////
                                setVRFWrapper
    //////////////////////////////////////////////////////////////*/

    function test_SetVRFWrapper_RevertWhenZero() public {
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.ZeroAddress.selector));
        nft.setVRFWrapper(address(0));
    }

    function test_SetVRFWrapper_EmitsEvent() public {
        address newWrapper = address(0x1234);
        vm.prank(admin);
        vm.expectEmit(false, false, false, true, address(nft));
        emit IATWOOGPassRarity.VRFWrapperUpdated(newWrapper);
        nft.setVRFWrapper(newWrapper);
    }

    /*//////////////////////////////////////////////////////////////
                                AIRDROP
    //////////////////////////////////////////////////////////////*/

    function test_Airdrop_RevertWhenCallerNotAdmin() public {
        bytes32 adminRole = nft.ADMIN_ROLE();
        vm.prank(buyer);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, buyer, adminRole));
        nft.airdropTo(buyer, IATWOOGPassRarity.Rarity.LEGENDARY);
    }

    function test_Airdrop_RevertWhenToZero() public {
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.ZeroAddress.selector));
        nft.airdropTo(address(0), IATWOOGPassRarity.Rarity.RARE);
    }

    function test_Airdrop_RevertWhenInvalidRarity_None() public {
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.InvalidRarity.selector));
        nft.airdropTo(buyer, IATWOOGPassRarity.Rarity.NONE);
    }

    function test_Airdrop_RevertWhenInvalidRarity_OutOfRange() public {
        // low-level call to pass out-of-range enum value
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.InvalidRarity.selector));
        bytes memory data = abi.encodeWithSelector(IATWOOGPassRarity.airdropTo.selector, buyer, uint8(4));
        (bool success, ) = address(nft).call(data);
        assertFalse(success);
    }

    function test_Airdrop_Succeeds_AssignsRarity() public {
        vm.prank(admin);
        nft.airdropTo(buyer, IATWOOGPassRarity.Rarity.LEGENDARY);
        assertEq(uint8(nft.tokenRarity(1)), uint8(IATWOOGPassRarity.Rarity.LEGENDARY));
    }

    function test_Airdrop_RevertWhenMaxSupplyExceeded() public {
        // Fill to max supply via standard mint path
        setWrapperPrice(0);
        grantMinter(admin);
        vm.prank(admin);
        nft.mintTo{value: 0}(buyer, 100);
        // Next airdrop exceeds
        vm.prank(admin);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassRarity.MaxSupplyExceeded.selector));
        nft.airdropTo(buyer, IATWOOGPassRarity.Rarity.COMMON);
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

    function test_TokenURI_RevertWhenTokenDoesNotExist() public {
        vm.expectRevert(IATWOOGPassRarity.TokenDoesNotExist.selector);
        nft.tokenURI(1);
    }

    function test_TokenURI_ReturnsEmptyWhenRarityNone() public {
        // Mint via VRF path; before fulfill rarity remains NONE
        setWrapperPrice(0);
        grantMinter(admin);
        vm.prank(admin);
        nft.mintTo{value: 0}(buyer, 1);

        // token 1 exists but rarity == NONE, tokenURI should be empty string
        assertEq(nft.tokenURI(1), "");
    }

    function test_TokenURI_ReturnsExpectedURIForEachRarity() public {
        // Configure URIs
        vm.startPrank(admin);
        nft.setRarityURI(IATWOOGPassRarity.Rarity.COMMON, "ipfs://common");
        nft.setRarityURI(IATWOOGPassRarity.Rarity.RARE, "ipfs://rare");
        nft.setRarityURI(IATWOOGPassRarity.Rarity.LEGENDARY, "ipfs://legend");
        vm.stopPrank();

        // Airdrop specific rarities to guarantee assignment
        vm.prank(admin);
        nft.airdropTo(buyer, IATWOOGPassRarity.Rarity.LEGENDARY); // tokenId 1
        assertEq(nft.tokenURI(1), "ipfs://legend");

        vm.prank(admin);
        nft.airdropTo(buyer, IATWOOGPassRarity.Rarity.RARE); // tokenId 2
        assertEq(nft.tokenURI(2), "ipfs://rare");

        vm.prank(admin);
        nft.airdropTo(buyer, IATWOOGPassRarity.Rarity.COMMON); // tokenId 3
        assertEq(nft.tokenURI(3), "ipfs://common");
    }

    /*//////////////////////////////////////////////////////////////
                               UUPS UPGRADE
    //////////////////////////////////////////////////////////////*/

    // Upgrade reverts when unauthorized
    function test_Upgrade_Reverts_WhenUnauthorized() public {
        ATWOOGPassRarityV2 newImpl = new ATWOOGPassRarityV2();
        bytes32 adminRole = nft.ADMIN_ROLE();

        vm.prank(buyer);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, buyer, adminRole));
        IUUPSUpgradableCaller(address(nft)).upgradeToAndCall(address(newImpl), "");
    }

    // Upgrade succeeds as admin
    function test_Upgrade_Succeeds_AsAdmin() public {
        ATWOOGPassRarityV2 newImpl = new ATWOOGPassRarityV2();

        vm.prank(admin);
        IUUPSUpgradableCaller(address(nft)).upgradeToAndCall(address(newImpl), "");

        // verify new implementation method reachable via proxy
        uint256 v = ATWOOGPassRarityV2(address(nft)).version();
        assertEq(v, 2);
    }

    /*//////////////////////////////////////////////////////////////
                              SET MAX SUPPLY
    //////////////////////////////////////////////////////////////*/

    function test_SetMaxSupply_Reverts_WhenNotAdmin() public {
        bytes32 adminRole = nft.ADMIN_ROLE();
        vm.prank(buyer);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, buyer, adminRole));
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
        emit IATWOOGPassRarity.MaxSupplyUpdated(newMaxSupply);
        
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


