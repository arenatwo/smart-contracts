// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {ERC20Burnable} from "@openzeppelin/contracts/token/ERC20/extensions/ERC20Burnable.sol";

/**
 * @title ATWO
 * @dev Simple ERC20 token with burning capabilities
 * @notice This token can only be burned by token holders
 */
contract ATWO is ERC20, ERC20Burnable {
    
    /// @dev Initial mint amount (1,000,000,000 ATWO with 18 decimals)
    uint256 public constant INITIAL_SUPPLY = 1_000_000_000 * 10**18;
    
    /*//////////////////////////////////////////////////////////////
                            CUSTOM ERRORS
    //////////////////////////////////////////////////////////////*/
    
    /// @dev Thrown when an invalid (zero) address is provided
    error InvalidAddress();
    
    /*//////////////////////////////////////////////////////////////
                            CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/
    
    /**
     * @dev Initializes the token with fixed name and symbol and mints INITIAL_SUPPLY to deployer
     * @param _multiSigWallet The address of the multi-sig wallet that will receive the initial supply
     */
    constructor(address _multiSigWallet) ERC20("ATWO", "ATWO") {
        if (_multiSigWallet == address(0)) revert InvalidAddress();
        _mint(_multiSigWallet, INITIAL_SUPPLY);
    }
}