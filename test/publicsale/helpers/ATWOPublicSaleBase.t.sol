// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {ATWOPublicSale} from "../../../src/contracts/ATWOPublicSale.sol";
import {IATWOPublicSale} from "../../../src/interfaces/IATWOPublicSale.sol";
import {ATWO} from "../../../src/contracts/ATWO.sol";
import {StableCoinMock} from "../../../script/mocks/StableCoinMock.sol";

// Simple upgraded implementation to test UUPS upgrade
contract ATWOPublicSaleV2 is ATWOPublicSale {
    function version() external pure returns (uint256) { return 2; }
}

interface IUUPSUpgradableCaller {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

abstract contract ATWOPublicSaleBaseTest is Test {

    ATWOPublicSale internal sale;
    ATWO internal atwo;
    StableCoinMock internal usdt;

    address internal admin;
    address internal user;
    address internal treasury;

    function setUp() public virtual {
        admin = makeAddr("admin");
        user = makeAddr("user");
        treasury = makeAddr("treasury");

        atwo = new ATWO();
        usdt = new StableCoinMock("MockUSDT", "mUSDT", address(this));
        usdt.mint(user, 1_000_000e18);

        // Deploy proxy
        ATWOPublicSale impl = new ATWOPublicSale();
        bytes memory initData = abi.encodeCall(ATWOPublicSale.initialize, (address(atwo), admin));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        sale = ATWOPublicSale(address(proxy));

        // Configure sale
        vm.startPrank(admin);
        sale.setStartTime(uint64(block.timestamp + 1));
        sale.setHardCapAtwo(10_000_000e18);
        sale.setTokenAllowed(address(usdt), true);
        sale.setTokenPrice(address(usdt), 1e18); // 1 USDT per 1 ATWO
        vm.stopPrank();

        // Seed ATWO inventory to sale via seed()
        atwo.transfer(admin, 1_000_000e18);
        vm.startPrank(admin);
        atwo.approve(address(sale), type(uint256).max);
        sale.seed(500_000e18);
        vm.stopPrank();

        // Move to live
        vm.warp(block.timestamp + 2);
    }
}


