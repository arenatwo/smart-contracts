// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {PausableUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";

import {ATWOOGPassRarity} from "./ATWOOGPassRarity.sol";
import {ATWOOGPassSimple} from "./ATWOOGPassSimple.sol";
import {IATWOOGPassSale} from "../interfaces/IATWOOGPassSale.sol";
import {IATWOOGPassRarity} from "../interfaces/IATWOOGPassRarity.sol";

contract ATWOOGPassSale is 
    Initializable, 
    UUPSUpgradeable, 
    AccessControlUpgradeable, 
    PausableUpgradeable,
    IATWOOGPassSale 
{
    using SafeERC20 for IERC20;

    /*//////////////////////////////////////////////////////////////
                                CONSTANTS
    //////////////////////////////////////////////////////////////*/

    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");
    bytes32 public constant UNPAUSER_ROLE = keccak256("UNPAUSER_ROLE");

    /// @dev Safety margin (in basis points) to suggest extra native token for VRF
    uint256 public constant VRF_SAFETY_BPS = 500; // 5%

    /*//////////////////////////////////////////////////////////////
                                STRUCTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Pass sale configuration
     */
    struct PassSaleConfig {
        uint256 remainingSupply;
        uint64 startTime;
        uint256 price; 
    }

    /*//////////////////////////////////////////////////////////////
                                VARIABLES
    //////////////////////////////////////////////////////////////*/

    /// @dev Pass contracts
    ATWOOGPassRarity public rookiePass;    
    ATWOOGPassRarity public proPass;       
    ATWOOGPassSimple public championPass;  

    /// @dev Pass sale configurations
    PassSaleConfig public rookieSaleConfig;
    PassSaleConfig public proSaleConfig;
    PassSaleConfig public championSaleConfig;

    /// @dev Allowed tokens
    mapping(address => bool) public allowedToken;

    /// @dev Treasury wallet address for receiving sale proceeds
    address public treasuryWallet;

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

    function initialize(address rookie, address pro, address champion, address admin) public initializer {
        if (rookie == address(0) || pro == address(0) || champion == address(0) || admin == address(0)) 
            revert AddressZero();

        __AccessControl_init();
        __UUPSUpgradeable_init();
        __Pausable_init();

        rookiePass = ATWOOGPassRarity(rookie);
        proPass = ATWOOGPassRarity(pro);
        championPass = ATWOOGPassSimple(champion);

        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(ADMIN_ROLE, admin);
        _grantRole(PAUSER_ROLE, admin);
        _grantRole(UNPAUSER_ROLE, admin);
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

    function setTokenAllowed(address token, bool allowed) external onlyRole(ADMIN_ROLE) {
        allowedToken[token] = allowed;

        emit TokenAllowed(token, allowed);
    }

    function setPrice(PassType passType, uint256 price) external onlyRole(ADMIN_ROLE) {
        PassSaleConfig storage passSaleConfig = _getPassConfig(passType);
        passSaleConfig.price = price;

        emit PriceSet(address(0), passType, price);
    }

    function setSupply(PassType passType, uint256 supply) external onlyRole(ADMIN_ROLE) {
        PassSaleConfig storage passSaleConfig = _getPassConfig(passType);
        passSaleConfig.remainingSupply = supply;

        emit SupplySet(passType, supply);
    }

    function setStartTime(PassType passType, uint64 startTime) external onlyRole(ADMIN_ROLE) {
        PassSaleConfig storage passSaleConfig = _getPassConfig(passType);
        passSaleConfig.startTime = startTime;

        emit StartTimeSet(passType, startTime);
    }

    function setTreasuryWallet(address treasury) external onlyRole(ADMIN_ROLE) {
        if (treasury == address(0)) revert AddressZero();
        
        address oldTreasury = treasuryWallet;
        treasuryWallet = treasury;

        emit TreasuryWalletSet(oldTreasury, treasury);
    }


    /*//////////////////////////////////////////////////////////////
                            EXTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function buy(address paymentToken, PassType passType) external payable whenNotPaused {
        PassSaleConfig storage passSaleConfig = _getPassConfig(passType);

        // Enforce sale is open by start time
        uint64 start = passSaleConfig.startTime;
        if (!(start != 0 && block.timestamp >= start)) revert NotOpenForType(passType);
        // Enforce token is allowed
        if (!allowedToken[paymentToken]) revert TokenNotAllowed(paymentToken);

        // Get price per type 
        uint256 price = passSaleConfig.price;
        // Enforce price is set
        if (price == 0) revert PriceZero(paymentToken);

        // Enforce remaining supply is not zero
        if (passSaleConfig.remainingSupply == 0) revert SoldOut(passType);

        // Update remaining supply
        passSaleConfig.remainingSupply -= 1;

        // Track balance before to properly forward any ETH leftover/refunds to buyer
        uint256 balanceBefore = address(this).balance - msg.value;

        // Transfer funds to contract
        IERC20(paymentToken).safeTransferFrom(msg.sender, address(this), price);
        
        // Transfer payment to treasury wallet 
        IERC20(paymentToken).safeTransfer(treasuryWallet, price);
        
        // Route to corresponding NFT contract
        if (passType == PassType.Rookie) {
            // Calculate VRF cost for Rookie pass
            uint256 vrfCost = rookiePass.estimateVRFCost(1);
            if (msg.value < vrfCost) revert InsufficientVrfFee();

            rookiePass.mintTo{value: vrfCost}(msg.sender, 1);
        } else if (passType == PassType.Pro) {
            // Calculate VRF cost for Pro pass
            uint256 vrfCost = proPass.estimateVRFCost(1);
            if (msg.value < vrfCost) revert InsufficientVrfFee();
            
            proPass.mintTo{value: vrfCost}(msg.sender, 1);
        } else {
            // Champion pass doesn't require VRF fee
            championPass.mintTo(msg.sender, 1);
        }

        // Forward any ETH increase (leftover/refunds) back to buyer
        uint256 refundToUser = address(this).balance - balanceBefore;
        if (refundToUser > 0) {
            (bool success, ) = msg.sender.call{value: refundToUser}("");
            require(success, "Refund failed");
        }

        emit Purchased(msg.sender, passType, paymentToken, price);
    }

    receive() external payable {}

    /*//////////////////////////////////////////////////////////////
                                VIEWS
    //////////////////////////////////////////////////////////////*/

    function remainingSupplyOf(PassType passType) external view returns (uint256) {
        return _getPassConfig(passType).remainingSupply;
    }

    function startTimeOf(PassType passType) external view returns (uint64) {
        return _getPassConfig(passType).startTime;
    }

    function priceOf(PassType passType) external view returns (uint256) {
        return _getPassConfig(passType).price;
    }

    function getPassConfig(PassType passType)
        external
        view
        returns (uint256 remaining, uint64 startTime, uint256 price)
    {
        PassSaleConfig storage passSaleConfig = _getPassConfig(passType);
        remaining = passSaleConfig.remainingSupply;
        startTime = passSaleConfig.startTime;
        price = passSaleConfig.price;
    }

    function calculateTotalCost(PassType passType, uint256 gasPrice) external view returns (uint256 totalCost) {
        uint256 minNative;
        if (passType == PassType.Rookie) {
            if (gasPrice > 0) {
                minNative = IATWOOGPassRarity(address(rookiePass)).estimateVRFCostWithGasPrice(1, gasPrice);
            } else {
                minNative = IATWOOGPassRarity(address(rookiePass)).estimateVRFCost(1);
            }
        } else if (passType == PassType.Pro) {
            if (gasPrice > 0) {
                minNative = IATWOOGPassRarity(address(proPass)).estimateVRFCostWithGasPrice(1, gasPrice);
            } else {
                minNative = IATWOOGPassRarity(address(proPass)).estimateVRFCost(1);
            }
        } else {
            return 0; // Champion: no VRF fee
        }

        // recommended = min * (1 + VRF_SAFETY_BPS/10000)
        totalCost = minNative + (minNative * VRF_SAFETY_BPS) / 10_000;
    }


    /*//////////////////////////////////////////////////////////////
                                INTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Gets the pass sale configuration
     * @param passType Pass type
     * @return passSaleConfig Pass sale configuration
     */
    function _getPassConfig(PassType passType) internal view returns (PassSaleConfig storage passSaleConfig) {
        if (passType == PassType.Rookie) return rookieSaleConfig;
        if (passType == PassType.Pro) return proSaleConfig;
        return championSaleConfig;
    }

    /*//////////////////////////////////////////////////////////////
                                UUPS FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Upgrades the implementation
     * @param newImplementation Address of the new implementation
     */
    function _authorizeUpgrade(address newImplementation) internal override onlyRole(ADMIN_ROLE) {}
}
