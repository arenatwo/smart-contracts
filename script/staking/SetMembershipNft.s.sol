// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOStaking} from "../../src/contracts/ATWOStaking.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title SetMembershipNft
 * @notice Sets the membership NFT contract for a franchise+tournament pair
 */
contract SetMembershipNft is Script {
    bytes32 constant FRANCHISE_ID = bytes32(uint256(0));
    bytes32 constant TOURNAMENT_ID = bytes32(uint256(1));
    address constant MEMBERSHIP_NFT = address(0);

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        address stakingAddr = NetworkAddresses.staking();

        console2.log("Setting membership NFT");
        console2.log("franchiseId"); console2.logBytes32(FRANCHISE_ID);
        console2.log("tournamentId"); console2.logBytes32(TOURNAMENT_ID);
        console2.log("nft"); console2.logAddress(MEMBERSHIP_NFT);

        console2.log("staking"); console2.logAddress(stakingAddr);
        ATWOStaking(stakingAddr).setMembershipNft(FRANCHISE_ID, TOURNAMENT_ID, MEMBERSHIP_NFT);

        vm.stopBroadcast();
    }
}


