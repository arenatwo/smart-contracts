// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {Voting} from "../../src/contracts/Voting.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

/**
 * @title DeployVoting
 * @notice Deploys Voting implementation and a UUPS proxy initialized with it
 */
contract DeployVoting is Script {
    address public constant ATWO_TOKEN = 0x0000000000000000000000000000000000000002; // TODO set

    function run() external {
        uint256 pk = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(pk);

        console2.log("Deploying Voting...");
        console2.log("Deployer:", deployer);

        vm.startBroadcast(pk);
        Voting implementation = new Voting();
        bytes memory initData = abi.encodeCall(Voting.initialize, (ATWO_TOKEN, deployer));
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), initData);
        Voting voting = Voting(address(proxy));
        vm.stopBroadcast();

        console2.log("Voting (proxy):", address(voting));
        console2.log("Voting (implementation):", address(implementation));
    }
}
