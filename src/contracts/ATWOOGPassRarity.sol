// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {PausableUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import {ERC721Upgradeable} from "@openzeppelin/contracts-upgradeable/token/ERC721/ERC721Upgradeable.sol";
import {IATWOOGPassRarity} from "../interfaces/IATWOOGPassRarity.sol";
import {IChainlinkVRFWrapper} from "../interfaces/IChainlinkVRFWrapper.sol";
import {VRFV2PlusClient} from "@chainlink/contracts/src/v0.8/vrf/libraries/VRFV2PlusClient.sol";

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

    /// @dev Max supply
    uint256 public maxSupply;

    /// @dev Token rarity
    mapping(uint256 => Rarity) public tokenRarity;
    string[4] public rarityURIs;

    /// @dev Rarity thresholds percentages
    uint256 public legendaryThreshold = 10; // 0-9 = 10%
    uint256 public rareThreshold = 30; // 10-29 = 30%

    /// @dev VRF management variables
    IChainlinkVRFWrapper public vrfWrapper; 
    uint32 public callbackGasLimit = 300_000;        
    uint16 public requestConfirmations = 3;

    /// @dev Max batch size
    uint8 public maxBatchSize = 10;        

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
        uint256 maxSupply_
    ) public initializer {
        __AccessControl_init();
        __Pausable_init();
        __ERC721_init(name_, symbol_);
        __UUPSUpgradeable_init();

        _grantRole(DEFAULT_ADMIN_ROLE, msg.sender);
        _grantRole(ADMIN_ROLE, msg.sender);
        _grantRole(MINTER_ROLE, msg.sender);
        _grantRole(PAUSER_ROLE, msg.sender);
        _grantRole(UNPAUSER_ROLE, msg.sender);

        vrfWrapper = IChainlinkVRFWrapper(wrapper_);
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

    function setRarityURI(Rarity rarity, string calldata uri) external onlyRole(ADMIN_ROLE) {
        if (uint8(rarity) > 3) revert InvalidRarity();

        rarityURIs[uint256(rarity)] = uri;

        emit RarityURIUpdated(rarity, uri);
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

        vrfWrapper = wrapper;

        emit VRFWrapperUpdated(wrapper);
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
        if (totalSupply() + quantity > maxSupply) revert MaxSupplyExceeded();

        // Mint NFTs
        uint256 startTokenId = _nextTokenId();
        _safeMint(to, quantity);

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
            uint256 requestId = vrfWrapper.requestRandomnessPayInNative{ value: reqPrice }(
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

    function tokenURI(uint256 tokenId) public view returns (string memory) {
        // Enforce tokenId exists
        if (!_exists(tokenId)) revert TokenDoesNotExist();

        // Enforce tokenId has a rarity
        Rarity rarity = tokenRarity[tokenId];
        if (rarity == Rarity.NONE) return "";

        return rarityURIs[uint256(rarity)];
    }

    /*//////////////////////////////////////////////////////////////
                                UUPS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Upgrades the implementation
     * @param newImplementation Address of the new implementation
     */
    function _authorizeUpgrade(address) internal override onlyRole(ADMIN_ROLE) {}
}


