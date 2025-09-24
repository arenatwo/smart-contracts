// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {PausableUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import {ReentrancyGuardUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";

import {IPresale} from "../interfaces/IPresale.sol";

/**
 * @title Presale
 * @dev Records contributions; enforces time window, per-token fixed prices and a total hard cap in ATWO sold.
 */
contract Presale is 
    Initializable, 
    AccessControlUpgradeable, 
    PausableUpgradeable, 
    ReentrancyGuardUpgradeable, 
    UUPSUpgradeable, 
    IPresale 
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

    /// @dev Multisig that receives funds immediately if set
    address public treasury;

    /// @dev Sale window
    uint64 public startTime;
    uint64 public endTime;

    /// @dev Allowed stablecoins and their fixed price per 1 ATWO (denominated in token's decimals)
    mapping(address => bool) public allowedToken;
    mapping(address => uint256) public pricePerATWO; // e.g., for USDT(6): 0.01 USDT/ATWO => pricePerATWO=10000 (1e4);

    /// @dev Accounting per user per token plus aggregate purchased ATWO
    mapping(address => mapping(address => uint256)) public contributedByToken; // user => token => amount
    mapping(address => uint256) public purchasedAtwoByUser; // in ATWO units (18-decimal semantics)
    uint256 public totalPurchasedAtwo; // global sold amount (ATWO units)
    uint256 public hardCapAtwo; // max ATWO sold in presale

    /*//////////////////////////////////////////////////////////////
                            CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    constructor() {
        _disableInitializers();
    }

    /*//////////////////////////////////////////////////////////////
                           INITIALIZE
    //////////////////////////////////////////////////////////////*/

    function initialize(address admin) public initializer {
        __AccessControl_init();
        __Pausable_init();
        __ReentrancyGuard_init();
        __UUPSUpgradeable_init();
        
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

    function setTimes(uint64 _startTime, uint64 _endTime) external onlyRole(ADMIN_ROLE) {
        if (!(_startTime < _endTime)) revert InvalidTimes(_startTime, _endTime);
        if (status() == IPresale.SaleStatus.Live) revert SaleLive();

        startTime = _startTime;
        endTime = _endTime;

        emit TimesUpdated(_startTime, _endTime);
    }

    function setHardCapAtwo(uint256 _hardCapAtwo) external onlyRole(ADMIN_ROLE) {
        hardCapAtwo = _hardCapAtwo;

        emit HardCapUpdated(_hardCapAtwo);
    }

    function setTokenAllowed(address token, bool allowed) external onlyRole(ADMIN_ROLE) {
        allowedToken[token] = allowed;

        emit TokenAllowed(token, allowed);
    }

    function setTokenPrice(address token, uint256 _pricePerATWO) external onlyRole(ADMIN_ROLE) {
        if (!allowedToken[token]) revert TokenNotAllowed(token);

        pricePerATWO[token] = _pricePerATWO;

        emit TokenPriceUpdated(token, _pricePerATWO);
    }

    function setTreasury(address _treasury) external onlyRole(ADMIN_ROLE) {
        treasury = _treasury;

        emit TreasuryUpdated(_treasury);
    }

    /*//////////////////////////////////////////////////////////////
                             VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function status() public view override returns (IPresale.SaleStatus) {
        if (block.timestamp < startTime) return IPresale.SaleStatus.NotStarted;
        if (block.timestamp <= endTime) return IPresale.SaleStatus.Live;

        return IPresale.SaleStatus.Ended;
    }

    function purchasedAtwo(address user) external view override returns (uint256) {
        return purchasedAtwoByUser[user];
    }

    /*//////////////////////////////////////////////////////////////
                          EXTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function contributeToken(address token, uint256 amount) external nonReentrant whenNotPaused {
        if (status() != IPresale.SaleStatus.Live) revert SaleNotLive();
        if (!allowedToken[token]) revert TokenNotAllowed(token);
        if (amount == 0) revert AmountZero();
        
        uint256 p = pricePerATWO[token];
        if (p == 0) revert PriceZero(token);

        // Compute ATWO purchased in 18-decimal units: amount * 1e18 / price
        uint256 purchased = (amount * 1e18) / p;
        if (purchased == 0) revert TooSmallPurchase();

        // Enforce hard cap on ATWO sold
        uint256 newTotal = totalPurchasedAtwo + purchased;
        if (hardCapAtwo != 0 && newTotal > hardCapAtwo) revert HardCapExceeded(newTotal, hardCapAtwo);

        contributedByToken[msg.sender][token] += amount;
        purchasedAtwoByUser[msg.sender] += purchased;
        totalPurchasedAtwo += purchased;

        // Forward funds to treasury if set; else hold in contract
        if (treasury != address(0)) {
            IERC20(token).safeTransferFrom(msg.sender, treasury, amount);
        } else {
            IERC20(token).safeTransferFrom(msg.sender, address(this), amount);
        }

        emit Contributed(msg.sender, token, amount, purchased);
    }

    /*//////////////////////////////////////////////////////////////
                                 UUPS
    //////////////////////////////////////////////////////////////*/

    function _authorizeUpgrade(address newImplementation) internal override onlyRole(ADMIN_ROLE) {}
}


