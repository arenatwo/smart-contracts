// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOStaking} from "../../src/contracts/ATWOStaking.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title SetLeagueWindow
 * @notice Sets the staking league window [startTime, endTime) for one league,
 *         parameterized via env so it can mirror the off-chain source of truth
 *         (Strapi league startDate/endDate).
 *
 *         The on-chain window is what the dapp reads to gate staking — an expired
 *         or unset window surfaces as "League is not currently active". It does
 *         NOT auto-sync from Strapi, so it must be set explicitly per league.
 *
 *         leagueId encodes like the dapp: ethers.encodeBytes32String(documentId)
 *         == `cast format-bytes32-string "<documentId>"`.
 *
 *         Example (Base Sepolia, mirroring Strapi "Arena Two Season 1"):
 *           DEPLOYER_PRIVATE_KEY=0x... \
 *           LEAGUE_ID=$(cast format-bytes32-string "ekic45uudaod9k0480l0ersl") \
 *           START_TIME=1780257600 \
 *           END_TIME=1782763140 \
 *           forge script script/staking/SetLeagueWindow.s.sol \
 *             --rpc-url https://sepolia.base.org --broadcast
 *
 *         Contract semantics: staking is allowed only within [startTime, endTime),
 *         and unstaking is blocked during that same interval.
 */
contract SetLeagueWindow is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        bytes32 leagueId = vm.envBytes32("LEAGUE_ID");
        uint64 startTime = uint64(vm.envUint("START_TIME"));
        uint64 endTime = uint64(vm.envUint("END_TIME"));

        require(
            startTime != 0 && endTime != 0 && startTime < endTime,
            "invalid window: need start < end, both non-zero"
        );

        address stakingAddr = NetworkAddresses.staking();
        require(stakingAddr != address(0), "staking address not set for this chain");
        ATWOStaking staking = ATWOStaking(stakingAddr);

        // Fail fast with a clear message when signed by a non-admin key.
        address sender = vm.addr(deployerPrivateKey);
        require(
            staking.hasRole(staking.ADMIN_ROLE(), sender),
            "broadcaster lacks ADMIN_ROLE on staking contract"
        );

        console2.log("staking", stakingAddr);
        console2.log("sender", sender);
        console2.log("leagueId");
        console2.logBytes32(leagueId);
        console2.log("startTime", uint256(startTime));
        console2.log("endTime", uint256(endTime));

        vm.startBroadcast(deployerPrivateKey);
        staking.setLeagueWindow(leagueId, startTime, endTime);
        vm.stopBroadcast();

        // Verify resulting window so a successful run is self-evident.
        (uint64 s, uint64 e) = staking.leagueWindowById(leagueId);
        console2.log("--- post-setup window ---");
        console2.log("startTime", uint256(s));
        console2.log("endTime", uint256(e));
        console2.log("block.timestamp", block.timestamp);
        console2.log("active at current block.timestamp", block.timestamp >= s && block.timestamp < e);
    }
}
