// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";
import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";

/// @title StableCoinMock
/// @notice Simple ERC20 mock intended for testnets and local testing.
///         Includes owner-restricted mint for controlled supply issuance.
contract StableCoinMock is ERC20, Ownable {
    uint256 public constant INITIAL_SUPPLY = 1_000_000e18; // 1M tokens

    constructor(string memory name_, string memory symbol_, address initialOwner_) ERC20(name_, symbol_) Ownable(initialOwner_) {
        _mint(initialOwner_, INITIAL_SUPPLY);
    }

    /// @notice Mint tokens to a recipient. Only callable by the owner.
    /// @param to Recipient address.
    /// @param amount Amount to mint.
    function mint(address to, uint256 amount) external onlyOwner {
        _mint(to, amount);
    }
}


