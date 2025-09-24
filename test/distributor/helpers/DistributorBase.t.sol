// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {Presale} from "../../../src/contracts/Presale.sol";
import {Distributor} from "../../../src/contracts/Distributor.sol";
import {ArenaTwo} from "../../../src/contracts/ArenaTwo.sol";
import {StableCoinMock} from "../../../script/mocks/StableCoinMock.sol";

// Simple upgraded implementation to test UUPS upgrade
contract DistributorV2 is Distributor {
    function version() external pure returns (uint256) { return 2; }
}

interface IUUPSUpgradableCaller {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

abstract contract DistributorBaseTest is Test {
    Presale internal presale;
    Distributor internal distributor;
    ArenaTwo internal atwo;
    StableCoinMock internal usdt;

    address internal admin;
    address internal user;
    address internal treasury;

    function setUp() public virtual {
        admin = makeAddr("admin");
        user = makeAddr("user");
        treasury = makeAddr("treasury");

        atwo = new ArenaTwo();
        usdt = new StableCoinMock("MockUSDT", "mUSDT", address(this));
        usdt.mint(user, 1_000_000e18);

        Presale pImpl = new Presale();
        bytes memory pInit = abi.encodeCall(Presale.initialize, (admin));
        ERC1967Proxy pProxy = new ERC1967Proxy(address(pImpl), pInit);
        presale = Presale(address(pProxy));

        vm.startPrank(admin);
        presale.setTimes(uint64(block.timestamp + 1), uint64(block.timestamp + 7 days));
        presale.setHardCapAtwo(10_000_000e18);
        presale.setTokenAllowed(address(usdt), true);
        presale.setTokenPrice(address(usdt), 1e18);
        presale.setTreasury(treasury);
        vm.stopPrank();

        vm.warp(block.timestamp + 2);

        Distributor dImpl = new Distributor();
        bytes memory dInit = abi.encodeCall(Distributor.initialize, (address(atwo), address(presale), admin));
        ERC1967Proxy dProxy = new ERC1967Proxy(address(dImpl), dInit);
        distributor = Distributor(address(dProxy));

        atwo.transfer(admin, 5_000e18);
    }
}


