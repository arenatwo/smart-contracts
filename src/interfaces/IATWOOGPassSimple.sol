// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title IATWOOGPassSimple
 * @dev Interface for the ATWOOGPassSimple contract
 */
interface IATWOOGPassSimple {

    /*//////////////////////////////////////////////////////////////
                                CUSTOM ERRORS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Thrown when a provided address is the zero address
     */
    error ZeroAddress();

    /**
     * @dev Thrown when a provided quantity is zero
     */
    error QuantityZero();

    /**
     * @dev Thrown when a provided batch is empty
     */
    error EmptyBatch();

    /**
     * @dev Thrown when a provided max supply is exceeded
     */
    error MaxSupplyExceeded();

    /*//////////////////////////////////////////////////////////////
                                EVENTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Emitted when the base URI is updated
     * @param baseURI Base URI
     */
    event BaseURIUpdated(string baseURI);
    
    
    /**
     * @dev Emitted when the max supply is updated
     * @param maxSupply Max supply
     */
    event MaxSupplyUpdated(uint256 maxSupply);

    /**
     * @dev Emitted when an NFT is minted
     * @param to Address of the recipient
     * @param startTokenId Start token ID
     * @param quantity Quantity of NFTs minted
     */
    event NFTMinted(address indexed to, uint256 indexed startTokenId, uint256 quantity);

    /*//////////////////////////////////////////////////////////////
                                INITIALIZE
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Initializes the ATWOOGPassSimple contract
     * @param name_ Name of the token
     * @param symbol_ Symbol of the token
     * @param maxSupply_ Max supply
     * @param admin Address of the admin
     */
    function initialize(string memory name_, string memory symbol_, uint256 maxSupply_, address admin) external;

    /*//////////////////////////////////////////////////////////////
                                EXTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Pauses the contract
     */
    function pause() external;

    /**
     * @dev Unpauses the contract
     */
    function unpause() external;

    /**
     * @dev Sets the base token URI
     * @param baseURI Base token URI
     */
    function setBaseURI(string calldata baseURI) external;

    /**
     * @dev Set the max supply
     * @param maxSupply Max supply
     */
    function setMaxSupply(uint256 maxSupply) external;

    /**
     * @dev Airdrops an NFT to a recipient
     * @param to Address of the recipient
     */
    function airdropTo(address to) external;

    /**
     * @dev Admin-only batch airdrop of NFTs
     * @param recipients Array of recipient addresses
     */
    function batchAirdropTo(address[] calldata recipients) external;

    /**
     * @dev Mints an NFT to a recipient
     * @param to Address of the recipient
     * @param quantity Quantity of NFTs to mint
     */
    function mintTo(address to, uint256 quantity) external;
}
