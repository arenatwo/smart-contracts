// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {ATWOOGPassRarity} from "src/contracts/ATWOOGPassRarity.sol";
import {IATWOOGPassRarity} from "src/interfaces/IATWOOGPassRarity.sol";
import {MockVRFWrapper} from "test/mocks/MockVRFWrapper.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

// Simple upgraded implementation to test UUPS upgrade
contract ATWOOGPassRarityV2 is ATWOOGPassRarity {
    function version() external pure returns (uint256) { return 2; }
}

interface IUUPSUpgradableCaller {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

contract ATWOOGPassRarityBase is Test {
    ATWOOGPassRarity internal nft;
    MockVRFWrapper internal wrapper;
    address internal admin = address(0xA11CE);
    address internal buyer = address(0xB0B);

    function setUp() public virtual {
        vm.startPrank(admin);
        ATWOOGPassRarity impl = new ATWOOGPassRarity();
        bytes memory initData = abi.encodeCall(ATWOOGPassRarity.initialize, ("ATWO OG Rarity", "ATWOR", address(0), 100, admin));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        nft = ATWOOGPassRarity(address(proxy));
        
        wrapper = new MockVRFWrapper(admin, address(nft), 1 ether);
        nft.setVRFWrapper(address(wrapper));
        vm.stopPrank();

        vm.deal(buyer, 100 ether);
        vm.deal(admin, 100 ether);
    }

    /*//////////////////////////////////////////////////////////////
                                HELPERS
    //////////////////////////////////////////////////////////////*/

    function grantMinter(address minter) internal {
        bytes32 role = nft.MINTER_ROLE();
        vm.prank(admin);
        nft.grantRole(role, minter);
    }

    function setWrapperPrice(uint256 p) internal {
        vm.prank(admin);
        wrapper.setPrice(p);
    }

    function switchConsumer(address newConsumer) internal {
        wrapper.setConsumer(newConsumer);
    }
}


