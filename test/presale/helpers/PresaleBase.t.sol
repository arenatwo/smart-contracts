// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {Presale} from "../../../src/contracts/Presale.sol";
import {Distributor} from "../../../src/contracts/Distributor.sol";
import {IPresale} from "../../../src/interfaces/IPresale.sol";
import {ArenaTwo} from "../../../src/contracts/ArenaTwo.sol";
import {StableCoinMock} from "../../../script/mocks/StableCoinMock.sol";

// Simple upgraded implementation to test UUPS upgrade
contract PresaleV2 is Presale {
    function version() external pure returns (uint256) { return 2; }
}

interface IUUPSUpgradableCaller {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

abstract contract PresaleBaseTest is Test {
    Presale internal presale;
    Distributor internal distributor;
    StableCoinMock internal usdt;
    ArenaTwo internal atwo;

    address internal admin;
    address internal user;
    address internal treasury;

    function setUp() public virtual {
        admin = makeAddr("admin");
        user = makeAddr("user");
        treasury = makeAddr("treasury");

        usdt = new StableCoinMock("MockUSDT", "mUSDT", address(this));
        usdt.mint(user, 1_000_000e18);
        atwo = new ArenaTwo();

        Presale impl = new Presale();
        bytes memory initData = abi.encodeCall(Presale.initialize, (admin));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        presale = Presale(address(proxy));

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
        Distributor dImpl = new Distributor();
        bytes memory dInit = abi.encodeCall(Distributor.initialize, (address(atwo), address(presale), admin));
        ERC1967Proxy dProxy = new ERC1967Proxy(address(dImpl), dInit);
        distributor = Distributor(address(dProxy));

        // fund admin with ATWO for seeding
        atwo.transfer(admin, 10_000e18);
    }
}


