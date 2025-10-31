// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {ATWOVesting} from "../../../src/contracts/ATWOVesting.sol";
import {ATWO} from "../../../src/contracts/ATWO.sol";

// Simple upgraded implementation to test UUPS upgrade
contract ATWOVestingV2 is ATWOVesting {
    function version() external pure returns (uint256) { return 2; }
}

interface IUUPSUpgradableCaller {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

abstract contract ATWOVestingBaseTest is Test {
    ATWOVesting internal vesting;
    ATWO internal atwo;

    address internal admin;
    address internal user;

    function setUp() public virtual {
        admin = makeAddr("admin");
        user = makeAddr("user");

        atwo = new ATWO();

        ATWOVesting impl = new ATWOVesting();
        bytes memory initData = abi.encodeCall(ATWOVesting.initialize, (address(atwo), admin));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        vesting = ATWOVesting(address(proxy));

        // Fund admin with tokens to seed the vesting contract during tests
        atwo.transfer(admin, 1_000_000e18);
    }
}



