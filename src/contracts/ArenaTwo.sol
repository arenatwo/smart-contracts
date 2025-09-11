// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {ERC20Burnable} from "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";

/**
 * @title ArenaTwo
 * @dev Simple ERC20 token with burning capabilities
 * @notice This token can only be burned by token holders
 */
contract ArenaTwo is ERC20, ERC20Burnable {
    
    /// @dev Initial mint amount (1,000,000 ATWO with 18 decimals)
    uint256 public constant INITIAL_SUPPLY = 1_000_000 * 10**18;
    
    /*//////////////////////////////////////////////////////////////
                            CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/
    
    /**
     * @dev Initializes the token with fixed name and symbol and mints INITIAL_SUPPLY to deployer
     */
    constructor() ERC20("ArenaTwo", "ATWO") {
        _mint(msg.sender, INITIAL_SUPPLY);
    }

}