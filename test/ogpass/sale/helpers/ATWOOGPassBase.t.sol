// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

import {ATWO} from "../../../../src/contracts/ATWO.sol";
import {ATWOOGPassRarity} from "../../../../src/contracts/ATWOOGPassRarity.sol";
import {ATWOOGPassSimple} from "../../../../src/contracts/ATWOOGPassSimple.sol";
import {ATWOOGPassSale} from "../../../../src/contracts/ATWOOGPassSale.sol";
import {IATWOOGPassSale} from "../../../../src/interfaces/IATWOOGPassSale.sol";
import {StableCoinMock} from "../../../../script/mocks/StableCoinMock.sol";
import {MockVRFWrapper} from "../../../mocks/MockVRFWrapper.sol";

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
    ATWOOGPassRarity internal rarityPassA;
    ATWOOGPassRarity internal rarityPassB;
    ATWOOGPassSimple internal simplePass;
    ATWOOGPassSale internal sale;
    StableCoinMock internal usdt;

    function setUp() public virtual {
        admin = makeAddr("admin");
        user = makeAddr("user");

        atwo = new ATWO();

        // Deploy two Rarity Passes as admin so roles are granted to admin
        vm.startPrank(admin);
        ATWOOGPassRarity implR = new ATWOOGPassRarity();
        bytes memory initR = abi.encodeCall(ATWOOGPassRarity.initialize, ("ATWO OG Rarity A", "ATWORA", address(0), 100, admin));
        ERC1967Proxy proxyR1 = new ERC1967Proxy(address(implR), initR);
        rarityPassA = ATWOOGPassRarity(address(proxyR1));
        bytes memory initR2 = abi.encodeCall(ATWOOGPassRarity.initialize, ("ATWO OG Rarity B", "ATWORB", address(0), 100, admin));
        ERC1967Proxy proxyR2 = new ERC1967Proxy(address(implR), initR2);
        rarityPassB = ATWOOGPassRarity(address(proxyR2));

        // Deploy Simple Pass
        ATWOOGPassSimple implS = new ATWOOGPassSimple();
        bytes memory initS = abi.encodeCall(ATWOOGPassSimple.initialize, ("ATWO Pass Simple", "ATWOPS", 100, admin));
        ERC1967Proxy proxyS = new ERC1967Proxy(address(implS), initS);
        simplePass = ATWOOGPassSimple(address(proxyS));

        // Deploy Sale impl and proxy (wired to 2 rarity passes and 1 simple)
        ATWOOGPassSale saleImpl = new ATWOOGPassSale();
        bytes memory saleInit = abi.encodeCall(ATWOOGPassSale.initialize, (address(rarityPassA), address(rarityPassB), address(simplePass), admin));
        ERC1967Proxy saleProxy = new ERC1967Proxy(address(saleImpl), saleInit);
        sale = ATWOOGPassSale(payable(address(saleProxy)));
        vm.stopPrank();

        // Grant minter role to sale in all pass contracts
        vm.startPrank(admin);
        rarityPassA.grantRole(rarityPassA.MINTER_ROLE(), address(sale));
        rarityPassB.grantRole(rarityPassB.MINTER_ROLE(), address(sale));
        simplePass.grantRole(simplePass.MINTER_ROLE(), address(sale));
        // Set VRF wrappers for rarity passes, price 0
        MockVRFWrapper wA = new MockVRFWrapper(address(rarityPassA), 0);
        MockVRFWrapper wB = new MockVRFWrapper(address(rarityPassB), 0);
        rarityPassA.setVRFWrapper(address(wA));
        rarityPassB.setVRFWrapper(address(wB));
        vm.stopPrank();

        // Stable token mock and funds
        usdt = new StableCoinMock("MockUSDT", "mUSDT", address(this));
        usdt.mint(user, 1_000_000 ether);

        // Admin config
        vm.startPrank(admin);
        sale.setTokenAllowed(address(usdt), true);
        sale.setPrice(IATWOOGPassSale.PassType.Champion, 100 ether);
        sale.setPrice(IATWOOGPassSale.PassType.Pro, 50 ether);
        sale.setPrice(IATWOOGPassSale.PassType.Rookie, 10 ether);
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


