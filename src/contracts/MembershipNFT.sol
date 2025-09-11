// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ERC721} from "@openzeppelin/contracts/token/ERC721/ERC721.sol";
import {Strings} from "@openzeppelin/contracts/utils/Strings.sol";
import {AccessControl} from "@openzeppelin/contracts/access/AccessControl.sol";
 

/**
 * @title MembershipNFT
 * @dev ERC721 representing membership for a (franchiseId, tournamentId). URIs managed here; payments handled in Staking.
 */
contract MembershipNFT is ERC721, AccessControl {
    bytes32 public constant ADMIN_ROLE = DEFAULT_ADMIN_ROLE;
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");

    /*//////////////////////////////////////////////////////////////
                              VARIABLES
    //////////////////////////////////////////////////////////////*/
    string private baseTokenUri;
    uint256 private nextTokenId;

    constructor(string memory name_, string memory symbol_) ERC721(name_, symbol_) {
        _grantRole(ADMIN_ROLE, msg.sender);
        _grantRole(MINTER_ROLE, msg.sender);
    }

    /*//////////////////////////////////////////////////////////////
                            ADMIN FUNCTIONS
    //////////////////////////////////////////////////////////////*/
    /**
     * @dev Emitted when base token URI is updated
     * @param newBaseUri New base URI value
     */
    event BaseUriUpdated(string newBaseUri);

    /**
     * @dev Update base token URI used by `tokenURI`
     * @param newBaseUri New base URI
     */
    function setBaseUri(string memory newBaseUri) external onlyRole(ADMIN_ROLE) {
        baseTokenUri = newBaseUri;
        emit BaseUriUpdated(newBaseUri);
    }

    /*//////////////////////////////////////////////////////////////
                             VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/
    /**
     * @dev Returns true if `user` holds at least one membership token
     */
    function hasMembership(address user) external view returns (bool) {
        return balanceOf(user) > 0;
    }

    function tokenURI(uint256 tokenId) public view override returns (string memory) {
        _requireOwned(tokenId);
        return string(abi.encodePacked(baseTokenUri, Strings.toString(tokenId)));
    }

    /*//////////////////////////////////////////////////////////////
                           MINTER FUNCTIONS
    //////////////////////////////////////////////////////////////*/
    /**
     * @dev Mint a new membership token to `to`
     * @param to Recipient address
     */
    function mintMembership(address to) external onlyRole(MINTER_ROLE) {
        uint256 tokenId = ++nextTokenId;
        _safeMint(to, tokenId);
    }

    function supportsInterface(bytes4 interfaceId) public view override(ERC721, AccessControl) returns (bool) {
        return super.supportsInterface(interfaceId);
    }
}