// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOStaking} from "../../src/contracts/ATWOStaking.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title SetMembershipNft
 * @notice Sets the membership NFT contract for a league
 */
contract SetMembershipNft is Script {
    bytes32 constant LEAGUE_ID = bytes32(uint256(1));
    bytes32 constant TEAM_ID = bytes32(uint256(1));
    address constant MEMBERSHIP_NFT = address(0);

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        address stakingAddr = NetworkAddresses.staking();

        console2.log("Setting membership NFT");
        console2.log("leagueId"); console2.logBytes32(LEAGUE_ID);
        console2.log("teamId"); console2.logBytes32(TEAM_ID);
        console2.log("nft"); console2.logAddress(MEMBERSHIP_NFT);

        console2.log("staking"); console2.logAddress(stakingAddr);
        ATWOStaking(stakingAddr).setMemberNft(LEAGUE_ID, TEAM_ID, MEMBERSHIP_NFT);

        vm.stopBroadcast();
    }
}


