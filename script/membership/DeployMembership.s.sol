// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {ATWOMemberNFT} from "../../src/contracts/ATWOMemberNFT.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {NetworkAddresses} from "../NetworkAddresses.sol";

/**
 * @title DeployMembership
 * @notice Deploys the Membership NFT contract
 */
contract DeployMembership is Script {
    
    string public constant NAME = "Team USA - Arena Two Season 1 - Membership";
    string public constant SYMBOL = "Team-USA-ATWO-SEASON-1-MEM";
    string public constant BASE_URI = "https://firebasestorage.googleapis.com/v0/b/arenatwocom.firebasestorage.app/o/membership-nfts%2Fteam-usa-arena-two-season-1-membership.json?alt=media&token=0c31bbd3-358c-4a2b-b401-ec5578638a21";

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("DEPLOYER_PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console2.log("Deploying ATWOMemberNFT...");
        console2.log("Deployer:", deployer);

        vm.startBroadcast(deployerPrivateKey);

        ATWOMemberNFT impl = new ATWOMemberNFT();
        bytes memory initData = abi.encodeCall(ATWOMemberNFT.initialize, (NAME, SYMBOL, deployer));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        ATWOMemberNFT nft = ATWOMemberNFT(address(proxy));
        
        nft.setBaseUri(BASE_URI);

        // Grant minter role to staking proxy
        address staking = NetworkAddresses.staking();
        nft.grantRole(nft.MINTER_ROLE(), staking);

        vm.stopBroadcast();

        console2.log("ATWOMemberNFT impl:", address(impl));
        console2.log("ATWOMemberNFT proxy:", address(nft));
        console2.log("BaseURI:", BASE_URI);
    }
}


