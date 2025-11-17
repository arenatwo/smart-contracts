// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {ATWO} from "../../src/contracts/ATWO.sol";

/**
 * @title ERC20TokenTest
 * @dev Test contract for ERC20Token
 */
contract ATWOTest is Test {
    ATWO public token;
    address public owner;
    address public user1;
    address public user2;
    
    // Test parameters
    string public constant TOKEN_NAME = "Test Token";
    string public constant TOKEN_SYMBOL = "TEST";
    uint256 public constant INITIAL_SUPPLY = 1_000_000_000 * 10**18;
    
    function setUp() public {
        owner = makeAddr("owner");
        user1 = makeAddr("user1");
        user2 = makeAddr("user2");
        
        // Deploy token minting to owner multisig
        token = new ATWO(owner);
    }
    
    /*//////////////////////////////////////////////////////////////
                               EXTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    // Initial state is correct
    function test_InitialState() public view {
        assertEq(token.name(), "ATWO");
        assertEq(token.symbol(), "ATWO");
        assertEq(token.decimals(), 18);
        assertEq(token.totalSupply(), 1_000_000_000 * 10**18);
        assertEq(token.balanceOf(owner), 1_000_000_000 * 10**18);
    }

    // Constructor reverts when multisig is zero address
    function test_Constructor_Reverts_ZeroAddress() public {
        vm.expectRevert(ATWO.InvalidAddress.selector);
        new ATWO(address(0));
    }

    // Burn reduces user balance and total supply
    function test_Burn() public {
        uint256 burnAmount = 1000 * 10**18;
        
        // Give some tokens to user1
        vm.prank(owner);
        bool ok1 = token.transfer(user1, burnAmount);
        assertTrue(ok1);
        
        // User1 burns their tokens
        vm.prank(user1);
        token.burn(burnAmount);
        
        assertEq(token.balanceOf(user1), 0);
        assertEq(token.totalSupply(), 1_000_000_000 * 10**18 - burnAmount);
    }

    // Burn reverts when insufficient balance
    function test_Burn_InsufficientBalance() public {
        uint256 burnAmount = 1000 * 10**18;
        
        // User1 tries to burn more tokens than they have
        vm.prank(user1);
        vm.expectRevert();
        token.burn(burnAmount);
    }

    // Transfer updates balances accordingly
    function test_Transfer() public {
        uint256 transferAmount = 1000 * 10**18;
        
        vm.prank(owner);
        bool ok2 = token.transfer(user1, transferAmount);
        assertTrue(ok2);
        
        assertEq(token.balanceOf(user1), transferAmount);
        assertEq(token.balanceOf(owner), 1_000_000_000 * 10**18 - transferAmount);
    }

    // TransferFrom moves tokens with allowance
    function test_TransferFrom() public {
        uint256 transferAmount = 1000 * 10**18;
        
        // Approve user1 to spend owner's tokens
        vm.prank(owner);
        token.approve(user1, transferAmount);
        
        // User1 transfers from owner to user2
        vm.prank(user1);
        bool ok3 = token.transferFrom(owner, user2, transferAmount);
        assertTrue(ok3);
        
        assertEq(token.balanceOf(user2), transferAmount);
        assertEq(token.balanceOf(owner), 1_000_000_000 * 10**18 - transferAmount);
    }
}
