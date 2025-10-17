// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {PausableUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import {ERC721Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC721/ERC721Upgradeable.sol";
import {IATWOOGPassRarity} from "../interfaces/IATWOOGPassRarity.sol";
import {VRFV2PlusClient} from "@chainlink/contracts/src/v0.8/vrf/dev/libraries/VRFV2PlusClient.sol";
import {IVRFV2PlusWrapper} from "@chainlink/contracts/src/v0.8/vrf/dev/interfaces/IVRFV2PlusWrapper.sol";

/**
 * @title ATWOOGPassRarity
 * @dev Contract for the ATWOOGPassRarity contract
 */
contract ATWOOGPassRarity is 
    Initializable, 
    UUPSUpgradeable, 
    AccessControlUpgradeable, 
    PausableUpgradeable, 
    ERC721Upgradeable, 
    IATWOOGPassRarity 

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

    /// @dev Token rarity
    mapping(uint256 => Rarity) public tokenRarity;
    string[4] public rarityURIs;

    /// @dev Rarity thresholds percentages
    uint256 public legendaryThreshold; 
    uint256 public rareThreshold; 

    /// @dev VRF management variables
    IVRFV2PlusWrapper public vrfWrapper; 
    uint32 public callbackGasLimit;        
    uint16 public requestConfirmations;

    /// @dev Max batch size
    uint8 public maxBatchSize;        

    /// @dev Mint info
    struct MintInfo { address minter; uint256 startTokenId; uint256 quantity; uint256 paidAmount; }
    /// @dev Pending mints
    mapping(uint256 => MintInfo) private _pendingMints; 

    /*//////////////////////////////////////////////////////////////
                                CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /*//////////////////////////////////////////////////////////////
                                INITIALIZER
    //////////////////////////////////////////////////////////////*/

    function initialize(
        string memory name_,
        string memory symbol_,
        address wrapper_,
        uint256 maxSupply_,
        address admin
    ) public initializer {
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

        vrfWrapper = IVRFV2PlusWrapper(wrapper_);
        maxSupply = maxSupply_;

        callbackGasLimit = 300_000;
        requestConfirmations = 3;
        maxBatchSize = 10;
        legendaryThreshold = 10; // 0-9 = 10%
        rareThreshold = 30; // 10-29 = 30%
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

    function setRarityURI(Rarity rarity, string calldata uri) external onlyRole(ADMIN_ROLE) {
        rarityURIs[uint256(rarity)] = uri;

        emit RarityURIUpdated(rarity, uri);
    }

    function setMaxSupply(uint256 maxSupply_) external onlyRole(ADMIN_ROLE) {
        maxSupply = maxSupply_;

        emit MaxSupplyUpdated(maxSupply_);
    }

    function setRarityThresholds(uint256 legendaryPct, uint256 rarePct) external onlyRole(ADMIN_ROLE) {
        if (legendaryPct >= rarePct) revert BadThresholds();
        if (rarePct > 100) revert BadThresholds();

        legendaryThreshold = legendaryPct;
        rareThreshold = rarePct;

        emit RarityThresholdsUpdated(legendaryPct, rarePct);
    }

    function setVRFConfig(uint32 gasLimit, uint16 confs, uint8 batchSize) external onlyRole(ADMIN_ROLE) {
        if (gasLimit < 200_000) revert InvalidGasLimit();
        if (batchSize == 0) revert BatchZero();

        callbackGasLimit = gasLimit;
        requestConfirmations = confs;
        maxBatchSize = batchSize;

        emit VRFConfigUpdated(gasLimit, confs, batchSize);
    }

    function setVRFWrapper(address wrapper) external onlyRole(ADMIN_ROLE) {
        if (wrapper == address(0)) revert ZeroAddress();

        vrfWrapper = IVRFV2PlusWrapper(wrapper);

        emit VRFWrapperUpdated(wrapper);
    }

    /*//////////////////////////////////////////////////////////////
                                AIRDROP
    //////////////////////////////////////////////////////////////*/

    function airdropTo(address to, Rarity rarity) external onlyRole(ADMIN_ROLE) whenNotPaused {
        if (to == address(0)) revert ZeroAddress();
        // Disallow NONE and out-of-range values
        if (uint8(rarity) == 0 || uint8(rarity) > 3) revert InvalidRarity();

        // Enforce max supply is not exceeded
        if (tokenIdCounter + 1 > maxSupply) revert MaxSupplyExceeded();

        uint256 newTokenId = tokenIdCounter + 1;
        _safeMint(to, newTokenId);
        tokenIdCounter += 1;

        tokenRarity[newTokenId] = rarity;
        emit RarityAssigned(newTokenId, rarity);
        
        emit NFTMinted(to, newTokenId, 1);
    }

    function batchAirdropTo(address[] calldata recipients, uint8[] calldata rarities) external onlyRole(MINTER_ROLE) whenNotPaused {
        if (recipients.length == 0) revert EmptyBatch();
        if (recipients.length != rarities.length) revert ArraysLengthMismatch();
        if (tokenIdCounter + recipients.length > maxSupply) revert MaxSupplyExceeded();
        
        uint256 startTokenId = tokenIdCounter + 1;
        
        for (uint256 i = 0; i < recipients.length; i++) {
            if (recipients[i] == address(0)) revert ZeroAddress();
            if (rarities[i] > 3) revert BadThresholds(); // 0=None, 1=Common, 2=Rare, 3=Legendary
            
            uint256 newTokenId = startTokenId + i;
            _safeMint(recipients[i], newTokenId);
            tokenRarity[newTokenId] = Rarity(rarities[i]);

            emit RarityAssigned(newTokenId, Rarity(rarities[i]));
            emit NFTMinted(recipients[i], newTokenId, 1);
        }
        
        tokenIdCounter += recipients.length;
    }

    /*//////////////////////////////////////////////////////////////
                                MINT
    //////////////////////////////////////////////////////////////*/

    function mintTo(address to, uint256 quantity) external payable onlyRole(MINTER_ROLE) whenNotPaused {
        // Enforce to is not the zero address
        if (to == address(0)) revert ZeroAddress();
        // Enforce quantity is not zero
        if (quantity == 0) revert QuantityZero();

        // Enforce VRF fee is sufficient
        uint256 totalCost = estimateVRFCost(quantity);
        if (msg.value < totalCost) revert InsufficientVrfFee();

        // Enforce max supply is not exceeded
        if (tokenIdCounter + quantity > maxSupply) revert MaxSupplyExceeded();

        // Mint NFTs
        uint256 startTokenId = tokenIdCounter + 1;
        for (uint256 i = 0; i < quantity; i++) {
            _safeMint(to, startTokenId + i);
        }
        tokenIdCounter += quantity;

        // Calculate remaining and current start token id
        uint256 remaining = quantity;
        uint256 currentStart = startTokenId;
        
        // Encode Chainlink VRF v2.5 extra args: nativePayment=true
        bytes memory extraArgs = VRFV2PlusClient._argsToBytes(
            VRFV2PlusClient.ExtraArgsV1({ nativePayment: true })
        );

        // Request randomness in batches
        while (remaining > 0) {
            // Calculate batch size
            uint32 batchSize = remaining > maxBatchSize ? uint32(maxBatchSize) : uint32(remaining);

            // Calculate request price
            uint256 reqPrice = vrfWrapper.calculateRequestPriceNative(callbackGasLimit, batchSize);

            // Request randomness
            uint256 requestId = vrfWrapper.requestRandomWordsInNative{ value: reqPrice }(
                callbackGasLimit,
                requestConfirmations,
                batchSize,
                extraArgs
            );

            // Store pending mints
            _pendingMints[requestId] = MintInfo({ 
                minter: msg.sender, 
                startTokenId: currentStart, 
                quantity: batchSize, 
                paidAmount: reqPrice 
            });

            emit RandomnessRequested(requestId, currentStart, batchSize, reqPrice);

            remaining -= batchSize;
            currentStart += batchSize;
        }

        // Refund leftover if any
        if (msg.value > totalCost) {
            (bool success, ) = msg.sender.call{ value: msg.value - totalCost }("");
            if (!success) revert RefundFailed();
        }

        emit NFTMinted(to, startTokenId, quantity);
    }

    /*//////////////////////////////////////////////////////////////
                                VRF CALLBACK
    //////////////////////////////////////////////////////////////*/

    function fulfillRandomWords(uint256 requestId, uint256[] calldata randomWords) external {
        // Enforce msg.sender is the VRF wrapper
        if (msg.sender != address(vrfWrapper)) revert OnlyWrapper();

        // Enforce requestId is pending
        MintInfo memory info = _pendingMints[requestId];
        if (info.quantity == 0) revert InvalidRequest();

        // Enforce random words is sufficient
        if (randomWords.length < info.quantity) revert InsufficientWords();

        // Assign rarities
        uint256 tokenId = info.startTokenId;
        for (uint256 i = 0; i < info.quantity; i++) {
            uint256 rnd = randomWords[i] % 100;
            Rarity rarity;
            if (rnd < legendaryThreshold) {
                rarity = Rarity.LEGENDARY;
            } else if (rnd < rareThreshold) {
                rarity = Rarity.RARE;
            } else {
                rarity = Rarity.COMMON;
            }
            tokenRarity[tokenId + i] = rarity;

            emit RarityAssigned(tokenId + i, rarity);
        }

        // Delete pending mints
        delete _pendingMints[requestId];
    }

    /*//////////////////////////////////////////////////////////////
                                VIEWS
    //////////////////////////////////////////////////////////////*/

    function tokenURI(uint256 tokenId) public view override returns (string memory) {
        if (_ownerOf(tokenId) == address(0)) revert TokenDoesNotExist();

        Rarity rarity = tokenRarity[tokenId];

        if (rarity == Rarity.NONE) {
            return "";
        }

        return rarityURIs[uint256(rarity)];
    }

    function estimateVRFCost(uint256 quantity) public view returns (uint256) {
        // Enforce quantity is not zero
        if (quantity == 0) revert QuantityZero();

        uint256 remaining = quantity;
        uint256 total;
        // Calculate total cost
        while (remaining > 0) {
            uint32 batch = remaining > maxBatchSize ? uint32(maxBatchSize) : uint32(remaining);
            total += IVRFV2PlusWrapper(vrfWrapper).calculateRequestPriceNative(callbackGasLimit, batch);
            remaining -= batch;
        }
        return total;
    }

    function estimateVRFCostWithGasPrice(uint256 quantity, uint256 gasPrice) public view returns (uint256) {
        // Enforce quantity is not zero
        if (quantity == 0) revert QuantityZero();

        uint256 remaining = quantity;
        uint256 total;
        // Calculate total cost with custom gas price
        while (remaining > 0) {
            uint32 batch = remaining > maxBatchSize ? uint32(maxBatchSize) : uint32(remaining);
            total += IVRFV2PlusWrapper(vrfWrapper).estimateRequestPriceNative(callbackGasLimit, batch, gasPrice);
            remaining -= batch;
        }
        return total;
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


