// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ArenaTwo} from "../../src/contracts/ArenaTwo.sol";

/**
 * @title DeployToken
 * @notice Deploys the ArenaTwo ERC20 token
 */
contract DeployToken is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console2.log("Deploying ArenaTwo token...");
        console2.log("Deployer:", deployer);

        vm.startBroadcast(deployerPrivateKey);

        ArenaTwo token = new ArenaTwo();
        
        vm.stopBroadcast();

        console2.log("Token deployed at:", address(token));
        console2.log("Total Supply:", token.totalSupply());
        console2.log("Deployer Balance:", token.balanceOf(deployer));
    }
}


