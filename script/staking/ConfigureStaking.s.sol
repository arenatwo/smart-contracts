// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {Staking} from "../../src/contracts/Staking.sol";

/**
 * @title ConfigureStaking
 * @notice Basic ops: pause/unpause
 */
contract ConfigureStaking is Script {
    address public constant STAKING_ADDRESS = 0x0000000000000000000000000000000000000000; // TODO set

    // Optional actions (enable as needed)
    bool public constant DO_SET_STABLE_TOKEN     = false;
    bool public constant DO_SET_MEMBERSHIP_PRICE = false;

    // New values
    address public constant NEW_STABLE_TOKEN     = 0x0000000000000000000000000000000000000000; // TODO set
    uint256 public constant NEW_MEMBERSHIP_PRICE = 0; // e.g., 50 ether

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        vm.startBroadcast(pk);

        Staking staking = Staking(STAKING_ADDRESS);
        console2.log("Configuring staking:", STAKING_ADDRESS);

        // Read current values
        console2.log("Current stable token:", address(staking.stableToken()));
        console2.log("Current membership price:", staking.membershipPriceStable());

        // Set stable token
        if (DO_SET_STABLE_TOKEN) {
            console2.log("Setting stable token to:", NEW_STABLE_TOKEN);
            staking.setStableToken(NEW_STABLE_TOKEN);
        }

        // Set membership price
        if (DO_SET_MEMBERSHIP_PRICE) {
            console2.log("Setting membership price to:", NEW_MEMBERSHIP_PRICE);
            staking.setMembershipPriceStable(NEW_MEMBERSHIP_PRICE);
        }

        vm.stopBroadcast();
        console2.log("Stable token (after):", address(staking.stableToken()));
        console2.log("Membership price (after):", staking.membershipPriceStable());
    }
}


