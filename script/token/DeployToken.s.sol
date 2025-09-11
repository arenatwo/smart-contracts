// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script, console} from "forge-std/Script.sol";
import {ArenaTwo} from "../../src/contracts/ArenaTwo.sol";

/**
 * @title DeployToken
 * @notice Deploys the ArenaTwo ERC20 token
 */
contract DeployToken is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console.log("Deploying ArenaTwo token...");
        console.log("Deployer:", deployer);

        vm.startBroadcast(deployerPrivateKey);
        ArenaTwo token = new ArenaTwo();
        vm.stopBroadcast();

        console.log("Token deployed at:", address(token));
        console.log("Total Supply:", token.totalSupply());
        console.log("Deployer Balance:", token.balanceOf(deployer));
    }
}


