// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {MembershipNFT} from "../../src/contracts/MembershipNFT.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title DeployMembership
 * @notice Deploys the Membership NFT contract
 */
contract DeployMembership is Script {
    
    string public constant NAME = "Franquise 0 - Tournament 0 - Membership";
    string public constant SYMBOL = "FRANQUISE0-TOURNAMENT0-MEM";
    string public constant BASE_URI = "ipfs://bafybeiazuzfw2ovb3sxpzexqbdhwpnxlwixi4fnn4fcuukwuwdpdpaiwpa/";

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console2.log("Deploying MembershipNFT...");
        console2.log("Deployer:", deployer);

        vm.startBroadcast(deployerPrivateKey);

        MembershipNFT impl = new MembershipNFT();
        bytes memory initData = abi.encodeCall(MembershipNFT.initialize, (NAME, SYMBOL, deployer));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        MembershipNFT nft = MembershipNFT(address(proxy));
        
        nft.setBaseUri(BASE_URI);

        // Grant minter role to staking proxy
        address staking = NetworkAddresses.staking();
        nft.grantRole(nft.MINTER_ROLE(), staking);

        vm.stopBroadcast();

        console2.log("MembershipNFT impl:", address(impl));
        console2.log("MembershipNFT proxy:", address(nft));
        console2.log("BaseURI:", BASE_URI);
    }
}


