// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {ATWOMemberNFT} from "../../src/contracts/ATWOMemberNFT.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

// Simple upgraded implementation to test UUPS upgrade
contract ATWOMemberNFTV2 is ATWOMemberNFT {
    function version() external pure returns (uint256) { return 2; }
}

interface IUUPSUpgradableCaller {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

contract ATWOMemberNFTTest is Test {
    ATWOMemberNFT private nft;
    address private owner;
    address private minter;
    address private user;

    // Mirror OZ AccessControl custom error for precise revert matching (account, role)
    error AccessControlUnauthorizedAccount(address account, bytes32 role);

    function setUp() public {
        owner = makeAddr("owner");
        minter = owner; // constructor grants ADMIN_ROLE and MINTER_ROLE to deployer
        user = makeAddr("user");

        vm.prank(owner);
        ATWOMemberNFT impl = new ATWOMemberNFT();
        bytes memory initData = abi.encodeCall(ATWOMemberNFT.initialize, ("Membership", "MEM", owner));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        nft = ATWOMemberNFT(address(proxy));
    }

    /*//////////////////////////////////////////////////////////////
                               ADMIN FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    // Set base URI emits event
    function test_SetBaseUri_EmitsEvent() public {
        string memory newBase = "ipfs://base/";

        vm.prank(owner);
        vm.expectEmit(false, false, false, true, address(nft));
        emit ATWOMemberNFT.BaseUriUpdated(newBase);

        nft.setBaseUri(newBase);
    }

    function test_TokenURI_Concatenation() public {
        // set base URI
        string memory newBase = "ipfs://metadata/";
        vm.prank(owner);
        nft.setBaseUri(newBase);

        // mint membership to user via MINTER_ROLE (owner has it by default)
        vm.prank(minter);
        nft.mintMembership(user);

        // tokenId starts at 1
        string memory uri = nft.tokenURI(1);
        assertEq(uri, string.concat(newBase, "1.json"));
    }

    /*//////////////////////////////////////////////////////////////
                               EXTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    // SupportsInterface returns true for supported interfaces
    function test_SupportsInterface() public view {
        // ERC165
        assertTrue(nft.supportsInterface(0x01ffc9a7));
        // ERC721
        assertTrue(nft.supportsInterface(0x80ac58cd));
        // AccessControl
        assertTrue(nft.supportsInterface(0x7965db0b));
        // random interface should be false
        assertFalse(nft.supportsInterface(0xffffffff));
    }

    /*//////////////////////////////////////////////////////////////
                               UUPS UPGRADE
    //////////////////////////////////////////////////////////////*/

    function test_Upgrade_Reverts_WhenUnauthorized() public {
        ATWOMemberNFTV2 newImpl = new ATWOMemberNFTV2();
        bytes32 adminRole = nft.ADMIN_ROLE();

        vm.prank(user);
        vm.expectRevert(abi.encodeWithSelector(AccessControlUnauthorizedAccount.selector, user, adminRole));
        IUUPSUpgradableCaller(address(nft)).upgradeToAndCall(address(newImpl), "");
    }

    function test_Upgrade_Succeeds_AsAdmin() public {
        ATWOMemberNFTV2 newImpl = new ATWOMemberNFTV2();

        vm.prank(owner);
        IUUPSUpgradableCaller(address(nft)).upgradeToAndCall(address(newImpl), "");

        // verify new implementation method reachable via proxy
        uint256 v = ATWOMemberNFTV2(address(nft)).version();
        assertEq(v, 2);
    }
}


