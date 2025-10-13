// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {PausableUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import {ERC721Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC721/ERC721Upgradeable.sol";
import {IATWOOGPassSimple} from "../interfaces/IATWOOGPassSimple.sol";

/**
 * @title ATWOOGPassSimple
 * @dev Contract for the ATWOOGPassSimple contract
 */
contract ATWOOGPassSimple is 
    Initializable, 
    UUPSUpgradeable, 
    AccessControlUpgradeable, 
    PausableUpgradeable, 
    ERC721Upgradeable, 
    IATWOOGPassSimple 
{

    /*//////////////////////////////////////////////////////////////
                                CONSTANTS
    //////////////////////////////////////////////////////////////*/

    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");
    bytes32 public constant UNPAUSER_ROLE = keccak256("UNPAUSER_ROLE");

    /*//////////////////////////////////////////////////////////////
                                VARIABLES
    //////////////////////////////////////////////////////////////*/

    /// @dev Incremental token id counter (tracks total minted)
    uint256 public tokenIdCounter;
    
    /// @dev Max supply
    uint256 public maxSupply;
    
    /// @dev Base token URI
    string public baseTokenURI;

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

    function initialize(string memory name_, string memory symbol_, uint256 maxSupply_, address admin) public initializer {
        if (admin == address(0)) revert ZeroAddress();
        
        __AccessControl_init();
        __Pausable_init();
        __ERC721_init(name_, symbol_);
        __UUPSUpgradeable_init();

        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(ADMIN_ROLE, admin);
        _grantRole(MINTER_ROLE, admin);
        _grantRole(PAUSER_ROLE, admin);
        _grantRole(UNPAUSER_ROLE, admin);

        maxSupply = maxSupply_;
    }

    /*//////////////////////////////////////////////////////////////
                                ADMIN FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function pause() external onlyRole(PAUSER_ROLE) {
        _pause();
    }

    function unpause() external onlyRole(UNPAUSER_ROLE) {
        _unpause();
    }

    function setBaseURI(string calldata baseURI) external onlyRole(ADMIN_ROLE) {
        baseTokenURI = baseURI;

        emit BaseURIUpdated(baseURI);
    }

    function setMaxSupply(uint256 maxSupply_) external onlyRole(ADMIN_ROLE) {
        maxSupply = maxSupply_;

        emit MaxSupplyUpdated(maxSupply_);
    }

    function airdropTo(address to) external onlyRole(ADMIN_ROLE) whenNotPaused {
        // Enforce to is not the zero address
        if (to == address(0)) revert ZeroAddress();
        // Enforce max supply is not exceeded
        if (tokenIdCounter + 1 > maxSupply) revert MaxSupplyExceeded();

        // Mint NFT
        uint256 newTokenId = tokenIdCounter + 1;
        _safeMint(to, newTokenId);
        tokenIdCounter += 1;
        
        emit NFTMinted(to, newTokenId, 1);
    }

    function batchAirdropTo(address[] calldata recipients) external onlyRole(MINTER_ROLE) whenNotPaused {
        if (recipients.length == 0) revert EmptyBatch();
        if (tokenIdCounter + recipients.length > maxSupply) revert MaxSupplyExceeded();
        
        uint256 startTokenId = tokenIdCounter + 1;
        
        for (uint256 i = 0; i < recipients.length; i++) {
            if (recipients[i] == address(0)) revert ZeroAddress();

            _safeMint(recipients[i], startTokenId + i);

            emit NFTMinted(recipients[i], startTokenId + i, 1);
        }
        
        tokenIdCounter += recipients.length;
    }

    /*//////////////////////////////////////////////////////////////
                                MINT
    //////////////////////////////////////////////////////////////*/

    function mintTo(address to, uint256 quantity) external onlyRole(MINTER_ROLE) whenNotPaused {
        // Enforce to is not the zero address
        if (to == address(0)) revert ZeroAddress();
        // Enforce quantity is not zero
        if (quantity == 0) revert QuantityZero();
        // Enforce max supply is not exceeded
        if (tokenIdCounter + quantity > maxSupply) revert MaxSupplyExceeded();

        // Mint NFTs
        uint256 startTokenId = tokenIdCounter + 1;
        for (uint256 i = 0; i < quantity; i++) {
            _safeMint(to, startTokenId + i);
        }
        tokenIdCounter += quantity;
        
        emit NFTMinted(to, startTokenId, quantity);
    }

    /*//////////////////////////////////////////////////////////////
                                VIEWS
    //////////////////////////////////////////////////////////////*/
    
    function tokenURI(uint256) public view override returns (string memory) {
        return baseTokenURI;
    }
    
    function supportsInterface(bytes4 interfaceId)
        public
        view
        override(AccessControlUpgradeable, ERC721Upgradeable)
        returns (bool)
    {
        return super.supportsInterface(interfaceId);
    }

    /*//////////////////////////////////////////////////////////////
                                UUPS FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Authorizes the upgrade of the contract
     * @param newImplementation The address of the new implementation
     * @notice Only callable by accounts with ADMIN_ROLE
     */
    function _authorizeUpgrade(address newImplementation) internal override onlyRole(ADMIN_ROLE) {}
}
