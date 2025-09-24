// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ERC721Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC721/ERC721Upgradeable.sol";
import {Strings} from "@openzeppelin/contracts/utils/Strings.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
 
/**
 * @title MembershipNFT
 * @dev ERC721 representing membership for a (franchiseId, tournamentId).
 */
contract MembershipNFT is Initializable, ERC721Upgradeable, AccessControlUpgradeable, UUPSUpgradeable {
    bytes32 public constant ADMIN_ROLE = DEFAULT_ADMIN_ROLE;
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");

    /*//////////////////////////////////////////////////////////////
                              VARIABLES
    //////////////////////////////////////////////////////////////*/
    string private baseTokenUri;
    uint256 private nextTokenId;

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(string memory name_, string memory symbol_, address admin) public initializer {
        __ERC721_init(name_, symbol_);
        __AccessControl_init();
        __UUPSUpgradeable_init();
        _grantRole(ADMIN_ROLE, admin);
        _grantRole(MINTER_ROLE, admin);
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
        return string(abi.encodePacked(baseTokenUri, Strings.toString(tokenId), ".json"));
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

    function supportsInterface(bytes4 interfaceId) public view override(ERC721Upgradeable, AccessControlUpgradeable) returns (bool) {
        return super.supportsInterface(interfaceId);
    }

    function _authorizeUpgrade(address newImplementation) internal override onlyRole(ADMIN_ROLE) {}
}