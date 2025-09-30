// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title IATWOMemberNFT
 * @dev Minimal interface for ATWOMemberNFT used by ATWOStaking
 */
interface IATWOMemberNFT {
    /**
     * @dev Returns whether the user holds a membership token
     * @param user Address of the user
     * @return bool True if the user holds a membership token
     */
    function hasMembership(address user) external view returns (bool);

    /**
     * @dev Mints a membership token to the given address
     * @param to Address of the user to mint the membership token to
     * @notice Caller must have MINTER_ROLE in the NFT contract
     */
    function mintMembership(address to) external;
}



