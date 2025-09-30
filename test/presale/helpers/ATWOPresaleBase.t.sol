// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {ATWOPresale} from "../../../src/contracts/ATWOPresale.sol";
import {ATWODistributor} from "../../../src/contracts/ATWODistributor.sol";
import {IATWOPresale} from "../../../src/interfaces/IATWOPresale.sol";
import {ATWO} from "../../../src/contracts/ATWO.sol";
import {StableCoinMock} from "../../../script/mocks/StableCoinMock.sol";

// Simple upgraded implementation to test UUPS upgrade
contract ATWOPresaleV2 is ATWOPresale {
    function version() external pure returns (uint256) { return 2; }
}

interface IUUPSUpgradableCaller {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

abstract contract ATWOPresaleBaseTest is Test {
    ATWOPresale internal presale;
    ATWODistributor internal distributor;
    StableCoinMock internal usdt;
    ATWO internal atwo;

    address internal admin;
    address internal user;
    address internal treasury;

    function setUp() public virtual {
        admin = makeAddr("admin");
        user = makeAddr("user");
        treasury = makeAddr("treasury");

        usdt = new StableCoinMock("MockUSDT", "mUSDT", address(this));
        usdt.mint(user, 1_000_000e18);
        atwo = new ATWO();

        ATWOPresale impl = new ATWOPresale();
        bytes memory initData = abi.encodeCall(ATWOPresale.initialize, (admin));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        presale = ATWOPresale(address(proxy));

        vm.startPrank(admin);
        presale.setTimes(uint64(block.timestamp + 1), uint64(block.timestamp + 7 days));
        presale.setHardCapAtwo(10_000_000e18);
        presale.setTokenAllowed(address(usdt), true);
        presale.setTokenPrice(address(usdt), 1e18);
        presale.setTreasury(treasury);
        vm.stopPrank();

        // live
        vm.warp(block.timestamp + 2);

        // Distributor
        ATWODistributor dImpl = new ATWODistributor();
        bytes memory dInit = abi.encodeCall(ATWODistributor.initialize, (address(atwo), address(presale), admin));
        ERC1967Proxy dProxy = new ERC1967Proxy(address(dImpl), dInit);
        distributor = ATWODistributor(address(dProxy));

        // fund admin with ATWO for seeding
        atwo.transfer(admin, 10_000e18);
    }
}


