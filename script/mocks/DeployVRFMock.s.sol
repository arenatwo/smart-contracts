// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {MockVRFWrapper} from "../../test/mocks/MockVRFWrapper.sol";

contract DeployVRFMock is Script {
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);
        
        console2.log("Deploying MockVRFWrapper...");
        console2.log("Deployer address:", deployer);
        console2.log("Deployer balance:", deployer.balance);
        
        vm.startBroadcast(deployerPrivateKey);
        
        MockVRFWrapper mockVRF = new MockVRFWrapper(deployer, address(0), 0);
        
        vm.stopBroadcast();
        
        console2.log("MockVRFWrapper deployed at:", address(mockVRF));
        console2.log("Mock cost per request:", mockVRF.MOCK_COST_PER_REQUEST());
        
        // Test the mock
        console2.log("\n=== Testing Mock VRF ===");
        uint256 testCost = mockVRF.calculateRequestPriceNative(200000, 1);
        console2.log("Test cost for 1 word:", testCost);
        console2.log("Test cost in BNB:", testCost / 1e18);
    }
}
