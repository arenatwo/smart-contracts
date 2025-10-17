// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title IATWOOGPassRarity
 * @dev Interface for the ATWOOGPassRarity contract
 */
interface IATWOOGPassRarity {

    /*//////////////////////////////////////////////////////////////
                                TYPES
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Rarity enum
     */
    enum Rarity { NONE, COMMON, RARE, LEGENDARY }
    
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
     * @dev Thrown when a provided VRF fee is insufficient
     */
    error InsufficientVrfFee();

    /**
     * @dev Thrown when a refund fails
     */
    error RefundFailed();

    /**
     * @dev Thrown when a request is invalid
     */
    error InvalidRequest();

    /**
     * @dev Thrown when a provided number of words is insufficient
     */
    error InsufficientWords();

    /**
     * @dev Thrown when a provided thresholds are invalid
     */
    error BadThresholds();

    /**
     * @dev Thrown when a provided batch size is zero
     */
    error BatchZero();

    /**
     * @dev Thrown when a provided gas limit is invalid
     */
    error InvalidGasLimit();

    /**
     * @dev Thrown when a provided wrapper is not the only wrapper
     */
    error OnlyWrapper();

    /**
     * @dev Thrown when a provided token does not exist
     */
    error TokenDoesNotExist();
 
     /**
      * @dev Thrown when an invalid rarity value is provided
      */
     error InvalidRarity();

    /**
     * @dev Thrown when a provided batch is empty
     */
    error EmptyBatch();

    /**
     * @dev Thrown when a provided arrays length mismatch
     */
    error ArraysLengthMismatch();

    /**
     * @dev Thrown when max supply would be exceeded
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
     * @param startTokenId Starting token ID
     * @param quantity Quantity of NFTs minted
     */
    event NFTMinted(address indexed to, uint256 indexed startTokenId, uint256 quantity);

    /**
     * @dev Emitted when randomness is requested
     * @param requestId Request ID
     * @param startTokenId Starting token ID
     * @param quantity Quantity of NFTs minted
     * @param totalCost Total cost of the request
     */
    event RandomnessRequested(uint256 indexed requestId, uint256 startTokenId, uint256 quantity, uint256 totalCost);

    /**
     * @dev Emitted when rarity is assigned
     * @param tokenId Token ID
     * @param rarity Rarity
     */
    event RarityAssigned(uint256 indexed tokenId, Rarity rarity);
 
     /**
      * @dev Emitted when a rarity URI is set
      * @param rarity Rarity
      * @param uri URI
      */
     event RarityURIUpdated(Rarity indexed rarity, string uri);
 
     /**
      * @dev Emitted when rarity thresholds are updated
      * @param legendaryPct Legendary threshold
      * @param rarePct Rare threshold
      */
     event RarityThresholdsUpdated(uint256 legendaryPct, uint256 rarePct);
 
     /**
      * @dev Emitted when VRF config is updated
      * @param gasLimit Gas limit
      * @param confs Confirmations
      * @param batchSize Batch size
      */
     event VRFConfigUpdated(uint32 gasLimit, uint16 confs, uint8 batchSize);
 
     /**
      * @dev Emitted when VRF wrapper is updated
      * @param wrapper Address of the VRF wrapper
      */
     event VRFWrapperUpdated(address wrapper);

    /*//////////////////////////////////////////////////////////////
                            INITIALIZE
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Initialize the contract
     * @param name_ Name of the token
     * @param symbol_ Symbol of the token
     * @param wrapper_ Address of the VRF wrapper
     * @param maxSupply_ Max supply
     * @param admin Address of the admin
     */
    function initialize(string memory name_, string memory symbol_, address wrapper_, uint256 maxSupply_, address admin) external;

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
     * @dev Set the rarity URI
     * @param rarity Rarity
     * @param uri URI
     */
    function setRarityURI(Rarity rarity, string calldata uri) external;

    /**
     * @dev Set the max supply
     * @param maxSupply Max supply
     */
    function setMaxSupply(uint256 maxSupply) external;

    /**
     * @dev Set the rarity thresholds
     * @param legendaryPct Legendary threshold
     * @param rarePct Rare threshold
     */ 
    function setRarityThresholds(uint256 legendaryPct, uint256 rarePct) external;

    /**
     * @dev Set the VRF config
     * @param gasLimit Gas limit
     * @param confs Confirmations
     * @param batchSize Batch size
     */
    function setVRFConfig(uint32 gasLimit, uint16 confs, uint8 batchSize) external;

    /** 
     * @dev Set the VRF wrapper
     * @param wrapper Address of the VRF wrapper
     */
    function setVRFWrapper(address wrapper) external;

    /**
     * @dev Admin-only direct mint of a single NFT with an explicit rarity, bypassing VRF
     * @param to Recipient address
     * @param rarity Explicit rarity to assign (COMMON, RARE, or LEGENDARY)
     */
    function airdropTo(address to, Rarity rarity) external;

    /**
     * @dev Admin-only batch airdrop of NFTs with explicit rarities
     * @param recipients Array of recipient addresses
     * @param rarities Array of rarities to assign
     */
    function batchAirdropTo(address[] calldata recipients, uint8[] calldata rarities) external;

    /**
     * @dev Mint NFTs
     * @param to Address of the recipient
     * @param quantity Quantity of NFTs to mint
     */
    function mintTo(address to, uint256 quantity) external payable;

    /*//////////////////////////////////////////////////////////////
                                 VIEWS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Estimate the cost of a VRF request
     * @param quantity Quantity of NFTs to mint
     * @return Cost of the VRF request
     */
    function estimateVRFCost(uint256 quantity) external view returns (uint256);

    /**
     * @dev Estimate the cost of a VRF request with custom gas price
     * @param quantity Quantity of NFTs to mint
     * @param gasPrice Gas price for the request
     * @return Cost of the VRF request
     */
    function estimateVRFCostWithGasPrice(uint256 quantity, uint256 gasPrice) external view returns (uint256);
}


