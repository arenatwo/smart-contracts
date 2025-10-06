// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {ERC721Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC721/ERC721Upgradeable.sol";
import {ERC721BurnableUpgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC721/extensions/ERC721BurnableUpgradeable.sol";
import {Strings} from "@openzeppelin/contracts/utils/Strings.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
 
/**
 * @title ATWOMemberNFT
 * @dev ERC721 representing membership for a (teamId, leagueId).
 */
contract ATWOMemberNFT is 
    Initializable, 
    ERC721Upgradeable,
    ERC721BurnableUpgradeable,
    AccessControlUpgradeable, 
    UUPSUpgradeable 
{

    /*//////////////////////////////////////////////////////////////
                                CONSTANTS
    //////////////////////////////////////////////////////////////*/

    bytes32 public constant ADMIN_ROLE = DEFAULT_ADMIN_ROLE;
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");

    /*//////////////////////////////////////////////////////////////
                                EVENTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Emitted when base token URI is updated
     * @param newBaseUri New base URI value
     */
    event BaseUriUpdated(string newBaseUri);

    /*//////////////////////////////////////////////////////////////
                              VARIABLES
    //////////////////////////////////////////////////////////////*/

    /// @dev Base token URI
    string private baseTokenUri;
    /// @dev Token ID counter
    uint256 private nextTokenId;

    /*//////////////////////////////////////////////////////////////
                                CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /*//////////////////////////////////////////////////////////////
                                INITIALIZE
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Initializes the ATWOMemberNFT contract
     * @param name_ Name of the token
     * @param symbol_ Symbol of the token
     * @param admin Address of the admin
     */
    function initialize(string memory name_, string memory symbol_, address admin) public initializer {
        __ERC721_init(name_, symbol_);
        __AccessControl_init();
        __UUPSUpgradeable_init();
        
        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(ADMIN_ROLE, admin);
        _grantRole(MINTER_ROLE, admin);
    }

    /*//////////////////////////////////////////////////////////////
                            ADMIN FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Update base token URI used by `tokenURI`
     * @param newBaseUri New base URI
     */
    function setBaseUri(string memory newBaseUri) external onlyRole(ADMIN_ROLE) {
        baseTokenUri = newBaseUri;
        emit BaseUriUpdated(newBaseUri);
    }

    /**
     * @dev Mint a new membership token to `to`
     * @param to Recipient address
     */
    function mintMembership(address to) external onlyRole(MINTER_ROLE) {
        uint256 tokenId = ++nextTokenId;
        _safeMint(to, tokenId);
    }

    /*//////////////////////////////////////////////////////////////
                           EXTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Returns true if `user` holds at least one membership token
     */
    function hasMembership(address user) external view returns (bool) {
        return balanceOf(user) > 0;
    }

    /**
     * @dev Returns the token URI
     * @param tokenId Token ID
     * @return Token URI
     */
    function tokenURI(uint256 tokenId) public view override returns (string memory) {
        _requireOwned(tokenId);
        return string(abi.encodePacked(baseTokenUri, Strings.toString(tokenId), ".json"));
    }

    /**
     * @dev Checks if the contract supports an interface
     * @param interfaceId Interface ID
     * @return Whether the contract supports the interface
     */
    function supportsInterface(bytes4 interfaceId) public view override(ERC721Upgradeable, AccessControlUpgradeable) returns (bool) {
        return super.supportsInterface(interfaceId);
    }

    /*//////////////////////////////////////////////////////////////
                               INTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Upgrades the implementation
     * @param newImplementation Address of the new implementation
     */
    function _authorizeUpgrade(address newImplementation) internal override onlyRole(ADMIN_ROLE) {}
}