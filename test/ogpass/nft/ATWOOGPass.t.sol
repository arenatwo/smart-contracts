// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {ATWOOGPass} from "../../../src/contracts/ATWOOGPass.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract ATWOOGPassV2 is ATWOOGPass {
    function version() external pure returns (uint256) { return 2; }
}

interface IUUPSUpgradableCaller {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

contract ATWOOGPassTest is Test {
    ATWOOGPass private nft;
    address private owner;
    address private user;

    error AccessControlUnauthorizedAccount(address account, bytes32 role);

    function setUp() public {
        owner = makeAddr("owner");
        user = makeAddr("user");

        ATWOOGPass impl = new ATWOOGPass();
        bytes memory initData = abi.encodeCall(ATWOOGPass.initialize, ("ATWO OG Pass", "ATWOPASS", "", owner));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        nft = ATWOOGPass(address(proxy));
    }

    /*//////////////////////////////////////////////////////////////
                               ADMIN FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    // Set base URI affects tokenURI
    function test_SetBaseURI_Affects_TokenURI() public {
        string memory base = "ipfs://ogpass/";
        vm.prank(owner);
        nft.setBaseURI(base);
        vm.prank(owner);
        uint256 tokenId = nft.mintTo(user);
        string memory uri = nft.tokenURI(tokenId);
        assertEq(uri, string.concat(base, vm.toString(tokenId)));
    }

    /*//////////////////////////////////////////////////////////////
                               EXTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    // SupportsInterface returns true for supported interfaces
    function test_SupportsInterface() public view {
        assertTrue(nft.supportsInterface(0x01ffc9a7));
        assertTrue(nft.supportsInterface(0x80ac58cd));
        assertTrue(nft.supportsInterface(0x7965db0b));
        assertFalse(nft.supportsInterface(0xffffffff));
    }

    /*//////////////////////////////////////////////////////////////
                               UUPS UPGRADE
    //////////////////////////////////////////////////////////////*/

    // Upgrade reverts when unauthorized
    function test_Upgrade_Reverts_WhenUnauthorized() public {
        ATWOOGPassV2 newImpl = new ATWOOGPassV2();
        bytes32 adminRole = nft.ADMIN_ROLE();
        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, adminRole));
        IUUPSUpgradableCaller(address(nft)).upgradeToAndCall(address(newImpl), "");
    }

    // Upgrade succeeds as admin
    function test_Upgrade_Succeeds_AsAdmin() public {
        ATWOOGPassV2 newImpl = new ATWOOGPassV2();
        vm.prank(owner);
        IUUPSUpgradableCaller(address(nft)).upgradeToAndCall(address(newImpl), "");
        uint256 v = ATWOOGPassV2(address(nft)).version();
        assertEq(v, 2);
    }
}
