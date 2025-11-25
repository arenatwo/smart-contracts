// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {PausableUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import {ReentrancyGuardUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";

import {ATWOUpgradeProxyTimelock} from "./ATWOUpgradeProxyTimelock.sol";
import {IATWOPresale} from "../interfaces/IATWOPresale.sol";

/**
 * @title ATWOPresale
 * @dev Records contributions; enforces time window, per-token fixed prices and a total hard cap in ATWO sold.
 */
contract ATWOPresale is 
    Initializable, 
    AccessControlUpgradeable, 
    PausableUpgradeable, 
    ReentrancyGuardUpgradeable, 
    ATWOUpgradeProxyTimelock,
    IATWOPresale 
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
    /// @dev Sale window
    uint64 public endTime;

    /// @dev Global purchased
    uint256 public totalPurchasedAtwo; 
    /// @dev Hard cap on total purchased ATWO
    uint256 public hardCapAtwo; 

    /// @dev Allowed stablecoins and their fixed price per 1 ATWO (denominated in token's decimals)
    mapping(address => bool) public allowedToken;
    /// @dev Price per 1 ATWO in payment token decimals
    mapping(address => uint256) public pricePerATWO; 

    /// @dev Accounting per user per token plus aggregate purchased ATWO
    mapping(address => mapping(address => uint256)) public contributedByToken; 
    /// @dev Per-user purchased
    mapping(address => uint256) public purchasedAtwoByUser;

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
        __ATWOUpgradeProxyTimelock_init(7 days);
        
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

    function setTimes(uint64 _startTime, uint64 _endTime) external onlyRole(ADMIN_ROLE) {
        if (!(_startTime < _endTime)) revert InvalidTimes(_startTime, _endTime);
        if (status() == IATWOPresale.ATWOSaleStatus.Live) revert SaleLive();
        // Block changes after sale has started (prevents historical manipulation)
        // Allow setting times if they haven't been set yet (startTime == 0) or if sale hasn't started
        if (startTime != 0 && status() != IATWOPresale.ATWOSaleStatus.NotStarted) revert SaleAlreadyStarted();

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

    function setUpgradeTimelockDelay(uint64 delay) external onlyRole(ADMIN_ROLE) {
        _setUpgradeTimelockDelay(delay);
    }

    /*//////////////////////////////////////////////////////////////
                             VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function status() public view override returns (IATWOPresale.ATWOSaleStatus) {
        if (block.timestamp < startTime) return IATWOPresale.ATWOSaleStatus.NotStarted;
        if (block.timestamp <= endTime) return IATWOPresale.ATWOSaleStatus.Live;

        return IATWOPresale.ATWOSaleStatus.Ended;
    }

    function purchasedAtwo(address user) external view override returns (uint256) {
        return purchasedAtwoByUser[user];
    }

    /*//////////////////////////////////////////////////////////////
                          EXTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function contributeToken(address paymentToken, uint256 amountPayment) external nonReentrant whenNotPaused {
        if (status() != IATWOPresale.ATWOSaleStatus.Live) revert SaleNotLive();
        if (!allowedToken[paymentToken]) revert TokenNotAllowed(paymentToken);
        if (amountPayment == 0) revert AmountZero();

        // Get price per ATWO
        uint256 price = pricePerATWO[paymentToken];
        // Enforce price is set
        if (price == 0) revert PriceZero(paymentToken);

        // Compute ATWO purchased in 18-decimal units: amount * 1e18 / price
        uint256 purchased = (amountPayment * 1e18) / price;
        // Enforce minimum purchase
        if (purchased == 0) revert TooSmallPurchase();

        // Enforce hard cap on ATWO sold
        uint256 newTotal = totalPurchasedAtwo + purchased;
        if (hardCapAtwo != 0 && newTotal > hardCapAtwo) revert HardCapExceeded(newTotal, hardCapAtwo);

        // Update per-user and global purchased
        contributedByToken[msg.sender][paymentToken] += amountPayment;
        purchasedAtwoByUser[msg.sender] += purchased;
        totalPurchasedAtwo += purchased;

        // Forward funds to treasury if set; else hold in contract
        if (treasury != address(0)) {
            IERC20(paymentToken).safeTransferFrom(msg.sender, treasury, amountPayment);
        } else {
            IERC20(paymentToken).safeTransferFrom(msg.sender, address(this), amountPayment);
        }

        emit Contributed(msg.sender, paymentToken, amountPayment, purchased);
    }

    /*//////////////////////////////////////////////////////////////
                                 UUPS
    //////////////////////////////////////////////////////////////*/

    function _authorizeUpgrade(address newImplementation) internal override onlyRole(ADMIN_ROLE) {
        _checkTimelock(newImplementation);
    }
}


