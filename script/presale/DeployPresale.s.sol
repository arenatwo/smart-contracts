// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {Presale} from "../../src/contracts/Presale.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract DeployPresale is Script {
    function run() external {
        uint256 pk = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(pk);

        uint64 startTime = uint64(vm.envUint("PRESALE_START_TIME"));
        uint64 endTime = uint64(vm.envUint("PRESALE_END_TIME"));
        uint256 hardCapAtwo = vm.envUint("PRESALE_HARD_CAP_ATWO");

        address treasury = vm.envAddress("PRESALE_TREASURY");
        address token = vm.envAddress("PRESALE_TOKEN"); // single stable token for MVP
        uint256 pricePerATWO = vm.envUint("PRESALE_PRICE_PER_ATWO"); // token units per 1 ATWO

        console2.log("Deploying Presale...");
        console2.log("Deployer:", deployer);

        vm.startBroadcast(pk);
        Presale impl = new Presale();
        bytes memory initData = abi.encodeCall(Presale.initialize, (deployer));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        Presale presale = Presale(address(proxy));
        presale.setTimes(startTime, endTime);
        presale.setHardCapAtwo(hardCapAtwo);
        presale.setTokenAllowed(token, true);
        presale.setTokenPrice(token, pricePerATWO);
        presale.setTreasury(treasury);
        vm.stopBroadcast();

        console2.log("Presale (proxy):", address(presale));
        console2.log("Presale (implementation):", address(impl));
    }
}


