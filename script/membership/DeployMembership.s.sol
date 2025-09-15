// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {MembershipNFT} from "../../src/contracts/MembershipNFT.sol";

/**
 * @title DeployMembership
 * @notice Deploys the Membership NFT contract
 */
contract DeployMembership is Script {
    address public constant STAKING_ADDRESS = 0x0000000000000000000000000000000000000000; // TODO set
    
    string public constant NAME = "ArenaTwo Membership";
    string public constant SYMBOL = "ATWO-MEM";
    string public constant BASE_URI = "ipfs://Qm.../"; // TODO update

    function run() external {
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);

        console2.log("Deploying MembershipNFT...");
        console2.log("Deployer:", deployer);

        vm.startBroadcast(deployerPrivateKey);
        MembershipNFT nft = new MembershipNFT(NAME, SYMBOL);
        nft.setBaseUri(BASE_URI);

        // Grant minter role to staking contract
        nft.grantRole(nft.MINTER_ROLE(), STAKING_ADDRESS);

        vm.stopBroadcast();

        console2.log("MembershipNFT deployed at:", address(nft));
        console2.log("BaseURI:", BASE_URI);
    }
}


