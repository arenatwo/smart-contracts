// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {Voting} from "../../../src/contracts/Voting.sol";
import {ArenaTwo} from "../../../src/contracts/ArenaTwo.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

contract VotingBaseTest is Test {
    Voting internal voting;
    ArenaTwo internal atwo;

    address internal admin;
    address internal user;
    address internal treasury;

    bytes32 internal constant LEAGUE_ID = bytes32(uint256(1));
    bytes32 internal constant MATCH_ID = bytes32(uint256(1));
    bytes32 internal constant QUESTION_ID = bytes32(uint256(1));

    function setUp() public virtual {
        admin = makeAddr("admin");
        user = makeAddr("user");
        treasury = makeAddr("treasury");

        atwo = new ArenaTwo();

        // Deploy Voting implementation and UUPS proxy with initializer
        Voting impl = new Voting();
        bytes memory initData = abi.encodeCall(Voting.initialize, (address(atwo), admin));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), initData);
        voting = Voting(address(proxy));

        // fund user
        atwo.transfer(user, 1000 ether);

        // grant roles
        vm.prank(admin);
        voting.setTreasury(treasury);

        vm.prank(admin);
        voting.setPricePerVote(LEAGUE_ID, MATCH_ID, QUESTION_ID, 1 ether);

        vm.prank(admin);
        voting.openQuestion(LEAGUE_ID, MATCH_ID, QUESTION_ID);

        // enable default option 1 for base poll
        vm.prank(admin);
        voting.setQuestionOption(LEAGUE_ID, MATCH_ID, QUESTION_ID, bytes32(uint256(1)), true);
    }
}
