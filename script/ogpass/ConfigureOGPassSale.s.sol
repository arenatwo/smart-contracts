// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {IATWOOGPassSale} from "../../src/interfaces/IATWOOGPassSale.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title ConfigureOGPassSale
 * @dev Script to configure PassSaleConfig for all three OG Pass types with delays
 */
contract ConfigureOGPassSale is Script {
    
    // Hardcoded configuration parameters
    uint256 public constant ROOKIE_SUPPLY = 1000;
    uint256 public constant PRO_SUPPLY = 100;
    uint256 public constant CHAMPION_SUPPLY = 10;
    
    // Allowed tokens (BSC mainnet addresses)
    address public constant USDC_ADDRESS = 0x8AC76a51cc950d9822D68b83fE1Ad97B32Cd580d;
    address public constant USDT_ADDRESS = 0x55d398326f99059fF775485246999027B3197955;
    
    // Treasury wallet address
    address public constant TREASURY_WALLET = 0xF66D5276bDc188c9866868fCade9b02b6e23Ee7b;
    
    // Prices in wei (adjust as needed)
    uint256 public constant ROOKIE_PRICE_STABLECOIN = 300 ether; // 300 USDC
    uint256 public constant PRO_PRICE_STABLECOIN = 1000 ether;    // 1000 USDC
    uint256 public constant CHAMPION_PRICE_STABLECOIN = 5000 ether; // 5000 USDC
    
    // Start times (will be set to current timestamp + 1 hour for immediate availability)
    uint64 public constant START_TIME_DELAY = 3600; // 1 hour delay
    
    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);
        
        address saleAddress = NetworkAddresses.ogPassSale();
        require(saleAddress != address(0), "OG Pass Sale not deployed");
        
        IATWOOGPassSale sale = IATWOOGPassSale(saleAddress);
        
        console2.log("Configuring OG Pass Sale with delays...");
        console2.log("Deployer:", deployer);
        console2.log("Sale Contract:", saleAddress);
        console2.log("USDC Token:", USDC_ADDRESS);
        console2.log("USDT Token:", USDT_ADDRESS);
        
        // Configure allowed tokens
        console2.log("\n=== Setting Allowed Tokens ===");
        console2.log("Allowing USDC:", USDC_ADDRESS);
        console2.log("Allowing USDT:", USDT_ADDRESS);
        
        vm.startBroadcast(deployerPrivateKey);
        sale.setTokenAllowed(USDC_ADDRESS, true);
        vm.stopBroadcast();
        
        // Wait 2 seconds between transactions
        vm.sleep(2000);
        
        vm.startBroadcast(deployerPrivateKey);
        sale.setTokenAllowed(USDT_ADDRESS, true);
        vm.stopBroadcast();

        // Configure supplies
        console2.log("\n=== Setting Supplies ===");
        console2.log("Rookie Supply:", ROOKIE_SUPPLY);
        console2.log("Pro Supply:", PRO_SUPPLY);
        console2.log("Champion Supply:", CHAMPION_SUPPLY);
        
        vm.sleep(2000);
        vm.startBroadcast(deployerPrivateKey);
        sale.setSupply(IATWOOGPassSale.PassType.Rookie, ROOKIE_SUPPLY);
        vm.stopBroadcast();
        
        vm.sleep(2000);
        vm.startBroadcast(deployerPrivateKey);
        sale.setSupply(IATWOOGPassSale.PassType.Pro, PRO_SUPPLY);
        vm.stopBroadcast();
        
        vm.sleep(2000);
        vm.startBroadcast(deployerPrivateKey);
        sale.setSupply(IATWOOGPassSale.PassType.Champion, CHAMPION_SUPPLY);
        vm.stopBroadcast();
        
        // Configure start times
        uint64 startTime = uint64(block.timestamp + START_TIME_DELAY);
        console2.log("\n=== Setting Start Times ===");
        console2.log("Start Time:", startTime);
        
        vm.sleep(2000);
        vm.startBroadcast(deployerPrivateKey);
        sale.setStartTime(IATWOOGPassSale.PassType.Rookie, startTime);
        vm.stopBroadcast();
        
        vm.sleep(2000);
        vm.startBroadcast(deployerPrivateKey);
        sale.setStartTime(IATWOOGPassSale.PassType.Pro, startTime);
        vm.stopBroadcast();
        
        vm.sleep(2000);
        vm.startBroadcast(deployerPrivateKey);
        sale.setStartTime(IATWOOGPassSale.PassType.Champion, startTime);
        vm.stopBroadcast();
        
        // Configure treasury wallet
        console2.log("\n=== Setting Treasury Wallet ===");
        console2.log("Treasury Wallet:", TREASURY_WALLET);
        
        vm.sleep(2000);
        vm.startBroadcast(deployerPrivateKey);
        sale.setTreasuryWallet(TREASURY_WALLET);
        vm.stopBroadcast();
        
        // Configure prices
        console2.log("\n=== Setting Prices ===");
        console2.log("Rookie Price (USDC):", ROOKIE_PRICE_STABLECOIN);
        console2.log("Pro Price (USDC):", PRO_PRICE_STABLECOIN);
        console2.log("Champion Price (USDC):", CHAMPION_PRICE_STABLECOIN);
        console2.log("Rookie Price (USDT):", ROOKIE_PRICE_STABLECOIN);
        console2.log("Pro Price (USDT):", PRO_PRICE_STABLECOIN);
        console2.log("Champion Price (USDT):", CHAMPION_PRICE_STABLECOIN);
        
        // Set unified prices (same across allowed stablecoins)
        vm.sleep(2000);
        vm.startBroadcast(deployerPrivateKey);
        sale.setPrice(IATWOOGPassSale.PassType.Rookie, ROOKIE_PRICE_STABLECOIN);
        vm.stopBroadcast();
        
        vm.sleep(2000);
        vm.startBroadcast(deployerPrivateKey);
        sale.setPrice(IATWOOGPassSale.PassType.Pro, PRO_PRICE_STABLECOIN);
        vm.stopBroadcast();
        
        vm.sleep(2000);
        vm.startBroadcast(deployerPrivateKey);
        sale.setPrice(IATWOOGPassSale.PassType.Champion, CHAMPION_PRICE_STABLECOIN);
        vm.stopBroadcast();
        
        console2.log("\n=== Configuration Complete ===");
        console2.log("All PassSaleConfig parameters have been set!");
        console2.log("USDC and USDT tokens are now allowed for purchases");
        console2.log("Treasury wallet configured:", TREASURY_WALLET);
    }
}
