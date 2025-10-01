// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {PausableUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";

import {ATWOOGPass} from "./ATWOOGPass.sol";
import {IATWOOGPassSale} from "../interfaces/IATWOOGPassSale.sol";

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

    /*//////////////////////////////////////////////////////////////
                                VARIABLES
    //////////////////////////////////////////////////////////////*/

    /// @dev ATWOOGPass contract
    ATWOOGPass public ogPass;

    /// @dev Allowed tokens
    mapping(address => bool) public allowedToken;

    /// @dev Price per type: type => price
    mapping(PassType => uint256) public pricePerType;

    /// @dev Remaining supply
    mapping(PassType => uint256) public remainingSupply;

    /// @dev Sale start time per type
    mapping(PassType => uint64) public startTimeByType;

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
     * @dev Initializes the ATWOOGPassSale contract
     * @param ogPassNft Address of the ATWOOGPass contract
     * @param admin Address of the admin
     */
    function initialize(address ogPassNft, address admin) public initializer {
        if (ogPassNft == address(0) || admin == address(0)) revert AddressZero();

        __AccessControl_init();
        __UUPSUpgradeable_init();
        __Pausable_init();

        ogPass = ATWOOGPass(ogPassNft);

        _grantRole(ADMIN_ROLE, admin);
        _grantRole(PAUSER_ROLE, admin);
        _grantRole(UNPAUSER_ROLE, admin);
    }

    /*//////////////////////////////////////////////////////////////
                                ADMIN FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function setTokenAllowed(address token, bool allowed) external onlyRole(ADMIN_ROLE) {
        allowedToken[token] = allowed;

        emit TokenAllowed(token, allowed);
    }

    function setPrice(address token, PassType passType, uint256 price) external onlyRole(ADMIN_ROLE) {
        // Enforce token is allowed
        if (!allowedToken[token]) revert TokenNotAllowed(token);

        pricePerType[passType] = price;

        emit PriceSet(token, passType, price);
    }

    function setSupply(PassType passType, uint256 supply) external onlyRole(ADMIN_ROLE) {
        remainingSupply[passType] = supply;

        emit SupplySet(passType, supply);
    }

    function setStartTime(PassType passType, uint64 startTime) external onlyRole(ADMIN_ROLE) {
        startTimeByType[passType] = startTime;

        emit StartTimeSet(passType, startTime);
    }

    function buy(address paymentToken, PassType passType) external whenNotPaused {
        // Enforce sale is open by start time
        uint64 start = startTimeByType[passType];
        if (!(start != 0 && block.timestamp >= start)) revert NotOpenForType(passType);
        // Enforce token is allowed
        if (!allowedToken[paymentToken]) revert TokenNotAllowed(paymentToken);

        // Get price per type
        uint256 price = pricePerType[passType];
        // Enforce price is set
        if (price == 0) revert PriceZero(paymentToken);

        // Enforce remaining supply is not zero
        if (remainingSupply[passType] == 0) revert SoldOut(passType);

        // Update remaining supply
        remainingSupply[passType] -= 1;

        // Transfer funds to contract
        IERC20(paymentToken).safeTransferFrom(msg.sender, address(this), price);
        ogPass.mintTo(msg.sender);

        emit Purchased(msg.sender, passType, paymentToken, price);
    }

    /*//////////////////////////////////////////////////////////////
                                PAUSE
    //////////////////////////////////////////////////////////////*/

    function pause() external onlyRole(PAUSER_ROLE) {
        _pause();
    }

    function unpause() external onlyRole(UNPAUSER_ROLE) {
        _unpause();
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
