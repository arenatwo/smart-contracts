// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {ATWOVestingBaseTest} from "./helpers/ATWOVestingBase.t.sol";

contract ATWOVestingUnlockedTest is ATWOVestingBaseTest {

    function test_GetUnlockedAmount_BeforeCliff_ReturnsZero() public {
        uint64 start = uint64(block.timestamp + 100);
        uint64 cliffDuration = 200;
        uint64 vestingDuration = 1_000;
        uint256 total = 5_000e18;

        // Fund contract with sufficient balance
        vm.startPrank(admin);
        atwo.transfer(address(vesting), total);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, total);
        vm.stopPrank();

        // Before cliff end
        uint256 unlocked1 = vesting.getUnlockedAmount(user, start + cliffDuration - 1);
        assertEq(unlocked1, 0);

        // Exactly at cliff end
        uint256 unlocked2 = vesting.getUnlockedAmount(user, start + cliffDuration);
        assertEq(unlocked2, 0);
    }

    function test_GetUnlockedAmount_MidVesting_IsLinear() public {
        uint64 start = uint64(block.timestamp + 100);
        uint64 cliffDuration = 100;
        uint64 vestingDuration = 1_000;
        uint256 total = 10_000e18;

        // Fund contract with sufficient balance
        vm.startPrank(admin);
        atwo.transfer(address(vesting), total);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, total);
        vm.stopPrank();

        // Quarter into vesting
        uint64 ts = start + cliffDuration + (vestingDuration / 4);
        uint256 expected = (total * (vestingDuration / 4)) / vestingDuration; // 25%
        uint256 unlocked = vesting.getUnlockedAmount(user, ts);
        assertEq(unlocked, expected);
    }

    function test_GetUnlockedAmount_AfterEnd_ReturnsTotal() public {
        uint64 start = uint64(block.timestamp + 100);
        uint64 cliffDuration = 50;
        uint64 vestingDuration = 500;
        uint256 total = 3_000e18;

        // Fund contract with sufficient balance
        vm.startPrank(admin);
        atwo.transfer(address(vesting), total);
        vesting.setSchedule(user, start, cliffDuration, vestingDuration, total);
        vm.stopPrank();

        // After vesting ends
        uint64 ts = start + cliffDuration + vestingDuration + 1;
        uint256 unlocked = vesting.getUnlockedAmount(user, ts);
        assertEq(unlocked, total);
    }
}


