// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {stdStorage, StdStorage} from "forge-std/StdStorage.sol";
import {ATWO} from "../../../src/contracts/ATWO.sol";
import {ATWOStaking} from "../../../src/contracts/ATWOStaking.sol";
import {IATWOStaking} from "../../../src/interfaces/IATWOStaking.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {ATWOMemberNFT} from "../../../src/contracts/ATWOMemberNFT.sol";
import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

// Minimal ERC20 stable mock for membership purchase tests
contract StableMock is ERC20 {
    constructor() ERC20("MockUSD", "mUSD") {}
    function mint(address to, uint256 amount) external { _mint(to, amount); }
}

// Simple upgraded implementation to test UUPS upgrade
contract ATWOStakingV2 is ATWOStaking {
    function version() external pure returns (uint256) { return 2; }
}

interface IUUPSUpgradableCaller {
    function upgradeToAndCall(address newImplementation, bytes calldata data) external payable;
}

abstract contract ATWOStakingBaseTest is Test {
    using stdStorage for StdStorage;

    ATWO public token;
    ATWOStaking public stakingContract;
    ATWOMemberNFT public membershipNft;
    address public owner;
    address public user1;
    address public user2;
    uint256 public constant MEMBERSHIP_PRICE = 50 * 10**18;

    function setUp() public virtual {
        owner = makeAddr("owner");
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");

        // Deploy token
        vm.prank(owner);
        token = new ATWO();

        // Deploy staking implementation and UUPS proxy
        ATWOStaking implementation = new ATWOStaking();
        bytes memory initData = abi.encodeCall(ATWOStaking.initialize, (address(token), address(0xBEEF), owner));
        ERC1967Proxy proxy = new ERC1967Proxy(address(implementation), initData);
        stakingContract = ATWOStaking(address(proxy));

        // Deploy Membership NFT (UUPS) and configure
        vm.startPrank(owner);
        ATWOMemberNFT mImpl = new ATWOMemberNFT();
        bytes memory mInit = abi.encodeCall(ATWOMemberNFT.initialize, ("Membership", "MEM", owner));
        ERC1967Proxy mProxy = new ERC1967Proxy(address(mImpl), mInit);
        membershipNft = ATWOMemberNFT(address(mProxy));
        membershipNft.grantRole(membershipNft.MINTER_ROLE(), address(stakingContract));
        vm.stopPrank();

        // Set admin parameters
        vm.prank(owner);
        stakingContract.setMembershipNft(bytes32(uint256(1)), bytes32(uint256(1)), address(membershipNft));
        vm.prank(owner);
        stakingContract.setFranchiseTreasury(bytes32(uint256(1)), owner);
        vm.prank(owner);
        stakingContract.setStableToken(address(0xBEEF));
        vm.prank(owner);
        stakingContract.setMembershipPriceStable(MEMBERSHIP_PRICE);

        // League window active
        vm.warp(1 days);
        vm.prank(owner);
        stakingContract.setLeagueWindow(bytes32(uint256(1)), uint64(block.timestamp), uint64(block.timestamp + 7 days));

        // Fund users with ATWO
        vm.prank(owner);
        bool okA = token.transfer(user1, 10000 * 10**18);
        assertTrue(okA);
        vm.prank(owner);
        bool okB = token.transfer(user2, 10000 * 10**18);
        assertTrue(okB);
    }
}


