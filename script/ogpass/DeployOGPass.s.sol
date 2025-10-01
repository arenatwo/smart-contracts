// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOOGPass} from "../../src/contracts/ATWOOGPass.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract DeployOGPass is Script {
    string public constant NAME = "ATWO OG Pass";
    string public constant SYMBOL = "ATWOPASS";
    string public constant BASE_URI = "ipfs://REPLACE_BASE_URI/";

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console2.log("Deploying ATWOOGPass...");
        console2.log("Deployer:", deployer);

        vm.startBroadcast(deployerPrivateKey);
        ATWOOGPass impl = new ATWOOGPass();
        bytes memory initData = abi.encodeCall(ATWOOGPass.initialize, (NAME, SYMBOL, BASE_URI, deployer));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        ATWOOGPass nft = ATWOOGPass(address(proxy));
        vm.stopBroadcast();

        console2.log("ATWOOGPass impl:", address(impl));
        console2.log("ATWOOGPass proxy:", address(nft));
        console2.log("BaseURI:", BASE_URI);
    }
}


