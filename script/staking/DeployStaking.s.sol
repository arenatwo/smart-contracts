// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {Staking} from "../../src/contracts/Staking.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

/**
 * @title DeployStaking
 * @notice Deploys Staking impl and initializes it
 */
contract DeployStaking is Script {
    address public constant STABLE_TOKEN = 0x27813F7EF9A5A65966641356db1D075AD5A871F6;
    address public constant ARENA_TWO_TOKEN = 0xc96F9FdBA20b9689C90A46bdc1161d75f9D4fe6A; 

    function run() external {
        uint256 pk = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(pk);

        console2.log("Deploying Staking (UUPS via ERC1967Proxy)...");
        console2.log("Deployer:", deployer);

        vm.startBroadcast(pk);

        Staking implementation = new Staking();
        bytes memory initData = abi.encodeCall(Staking.initialize, (ARENA_TWO_TOKEN, STABLE_TOKEN, deployer));
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), initData);
        Staking staking = Staking(address(proxy));

        vm.stopBroadcast();

        console2.log("Staking (proxy):", address(staking));
        console2.log("Staking (implementation):", address(implementation));
    }
}


