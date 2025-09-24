// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {Distributor} from "../../src/contracts/Distributor.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract DeployDistributor is Script {
    function run() external {
        uint256 pk = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(pk);

        address atwo = vm.envAddress("DISTRIBUTOR_ATWO");
        address presale = vm.envAddress("DISTRIBUTOR_PRESALE");
        uint64 tge = uint64(vm.envUint("DISTRIBUTOR_TGE_TIMESTAMP"));

        console2.log("Deploying Distributor...");
        console2.log("Deployer:", deployer);

        vm.startBroadcast(pk);
        Distributor impl = new Distributor();
        bytes memory initData = abi.encodeCall(Distributor.initialize, (atwo, presale, deployer));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        Distributor d = Distributor(address(proxy));
        if (tge != 0) {
            d.setTgeTimestamp(tge);
        }
        vm.stopBroadcast();

        console2.log("Distributor (proxy):", address(d));
        console2.log("Distributor (implementation):", address(impl));
    }
}


