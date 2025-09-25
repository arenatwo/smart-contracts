// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
interface IUUPSUpgradableCaller {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}
import {MembershipNFT} from "../../src/contracts/MembershipNFT.sol";

contract UpgradeMembership is Script {
    function run(address proxyAddress) external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        vm.startBroadcast(deployerPrivateKey);

        MembershipNFT newImpl = new MembershipNFT();
        console2.log("New MembershipNFT impl:", address(newImpl));

        IUUPSUpgradableCaller(proxyAddress).upgradeToAndCall(address(newImpl), "");
        console2.log("Upgraded proxy:", proxyAddress);

        vm.stopBroadcast();
    }
}


