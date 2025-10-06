// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {ATWOOGPassSimple} from "src/contracts/ATWOOGPassSimple.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract ATWOPassSimpleV2 is ATWOOGPassSimple {
    function version() external pure returns (uint256) { return 2; }
}

interface IUUPSUpgradableCallerSimple {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

contract ATWOPassSimpleBase is Test {
    ATWOOGPassSimple internal nft;
    address internal admin = address(0xA11CE);
    address internal user = address(0xB0B);

    function setUp() public virtual {
        vm.startPrank(admin);
        ATWOOGPassSimple impl = new ATWOOGPassSimple();
        bytes memory initData = abi.encodeCall(ATWOOGPassSimple.initialize, ("ATWO Pass Simple", "ATWOPS", 100, admin));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        nft = ATWOOGPassSimple(address(proxy));
        vm.stopPrank();

        vm.deal(user, 100 ether);
        vm.deal(admin, 100 ether);
    }
}
