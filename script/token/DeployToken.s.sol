// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWO} from "../../src/contracts/ATWO.sol";

/**
 * @title DeployToken
 * @notice Deploys the ATWO ERC20 token
 */
contract DeployToken is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);
        address multiSigWallet = 0x62bE9a48Cfb205F5dfC52A6A280Fd2CCB6C1A0C8;

        console2.log("Deploying ATWO token...");
        console2.log("Deployer:", deployer);
        console2.log("Multi-sig wallet:", multiSigWallet);

        vm.startBroadcast(deployerPrivateKey);

        ATWO token = new ATWO(multiSigWallet);
        
        vm.stopBroadcast();

        console2.log("Token deployed at:", address(token));
        console2.log("Total Supply:", token.totalSupply());
        console2.log("Deployer Balance:", token.balanceOf(deployer));
    }
}


