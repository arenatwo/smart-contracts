// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title IMembershipNFT
 * @dev Minimal interface for MembershipNFT used by Staking
 */
interface IMembershipNFT {
    /**
     * @dev Returns whether the user holds a membership token
     */
    function hasMembership(address user) external view returns (bool);

    /**
     * @dev Mints a membership token to the given address
     * @notice Caller must have MINTER_ROLE in the NFT contract
     */
    function mintMembership(address to) external;
}



