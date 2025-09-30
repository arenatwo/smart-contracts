// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

import {ATWO} from "../../../../src/contracts/ATWO.sol";
import {ATWOOGPass} from "../../../../src/contracts/ATWOOGPass.sol";
import {ATWOOGPassSale} from "../../../../src/contracts/ATWOOGPassSale.sol";
import {IATWOOGPassSale} from "../../../../src/interfaces/IATWOOGPassSale.sol";
import {StableCoinMock} from "../../../../script/mocks/StableCoinMock.sol";

// Simple upgraded implementation to test UUPS upgrade
contract ATWOOGPassSaleV2 is ATWOOGPassSale {
    function version() external pure returns (uint256) { return 2; }
}

interface IUUPSUpgradableCaller {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

abstract contract ATWOOGPassBaseTest is Test {
    address internal admin;
    address internal user;

    ATWO internal atwo;
    ATWOOGPass internal nft;
    ATWOOGPassSale internal sale;
    StableCoinMock internal usdt;

    function setUp() public virtual {
        admin = makeAddr("admin");
        user = makeAddr("user");

        atwo = new ATWO();

        // Deploy OG Pass impl and proxy
        ATWOOGPass ogImpl = new ATWOOGPass();
        bytes memory ogInit = abi.encodeCall(ATWOOGPass.initialize, ("ATWO OG Pass", "ATWOPASS", "https://base/", admin));
        ERC1967Proxy ogProxy = new ERC1967Proxy(address(ogImpl), ogInit);
        nft = ATWOOGPass(address(ogProxy));

        // Deploy Sale impl and proxy
        ATWOOGPassSale saleImpl = new ATWOOGPassSale();
        bytes memory saleInit = abi.encodeCall(ATWOOGPassSale.initialize, (address(nft), admin));
        ERC1967Proxy saleProxy = new ERC1967Proxy(address(saleImpl), saleInit);
        sale = ATWOOGPassSale(address(saleProxy));

        // Grant minter role to sale (wrap both calls under the same prank)
        vm.startPrank(admin);
        nft.grantRole(nft.MINTER_ROLE(), address(sale));
        vm.stopPrank();

        // Stable token mock and funds
        usdt = new StableCoinMock("MockUSDT", "mUSDT", address(this));
        usdt.mint(user, 1_000_000 ether);

        // Admin config
        vm.startPrank(admin);
        sale.setTokenAllowed(address(usdt), true);
        sale.setPrice(address(usdt), IATWOOGPassSale.PassType.Champion, 100 ether);
        sale.setPrice(address(usdt), IATWOOGPassSale.PassType.Pro, 50 ether);
        sale.setPrice(address(usdt), IATWOOGPassSale.PassType.Rookie, 10 ether);
        sale.setSupply(IATWOOGPassSale.PassType.Champion, 10);
        sale.setSupply(IATWOOGPassSale.PassType.Pro, 10);
        sale.setSupply(IATWOOGPassSale.PassType.Rookie, 10);
        // Set start times: Champion live now; others later by default
        sale.setStartTime(IATWOOGPassSale.PassType.Champion, uint64(block.timestamp));
        sale.setStartTime(IATWOOGPassSale.PassType.Pro, 0);
        sale.setStartTime(IATWOOGPassSale.PassType.Rookie, 0);
        vm.stopPrank();
    }
}


