// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {PublicSale} from "../../src/contracts/PublicSale.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

contract DeployPublicSale is Script {
    function run() external {
        uint256 pk = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(pk);

        console2.log("Deploying PublicSale...");
        console2.log("Deployer:", deployer);

        address atwoToken = NetworkAddresses.atwoToken();

        vm.startBroadcast(pk);
        PublicSale implementation = new PublicSale();
        bytes memory initData = abi.encodeCall(PublicSale.initialize, (atwoToken, deployer));
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), initData);
        PublicSale sale = PublicSale(address(proxy));
        vm.stopBroadcast();

        console2.log("PublicSale (proxy):", address(sale));
        console2.log("PublicSale (implementation):", address(implementation));
    }
}
