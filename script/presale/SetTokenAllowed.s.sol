// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {Presale} from "../../src/contracts/Presale.sol";

/**
 * @title SetTokenAllowed
 * @notice Batch update for Presale.allowedToken mapping
 * @dev Intended to be run multiple times as tokens are added/removed
 */
contract SetTokenAllowed is Script {
    // Update per network before running
    address public constant PRESALE_ADDRESS = 0x0000000000000000000000000000000000000000;

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console2.log("Configuring Presale.allowedToken...");
        console2.log("Deployer:", deployer);
        console2.log("Presale:", PRESALE_ADDRESS);

        // Define tokens and flags here. Keep arrays same length.
        address[] memory tokens = new address[](0);
        bool[] memory flags = new bool[](0);

        require(tokens.length == flags.length, "length mismatch");
        if (PRESALE_ADDRESS == address(0)) {
            console2.log("PRESALE_ADDRESS is zero; aborting to prevent misfire.");
            return;
        }

        Presale presale = Presale(PRESALE_ADDRESS);

        vm.startBroadcast(deployerPrivateKey);

        for (uint256 i = 0; i < tokens.length; i++) {
            presale.setTokenAllowed(tokens[i], flags[i]);
            console2.log("setTokenAllowed", tokens[i], flags[i]);
        }
        
        vm.stopBroadcast();
    }
}


