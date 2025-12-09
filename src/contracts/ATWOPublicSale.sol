// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {PausableUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import {ReentrancyGuardUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";

import {ATWOUpgradeProxyTimelock} from "./ATWOUpgradeProxyTimelock.sol";
import {IATWOPublicSale} from "../interfaces/IATWOPublicSale.sol";

/**
 * @title ATWOPublicSale
 * @notice Users buy ATWO at a fixed price and receive tokens immediately. Funds are held by the contract.
 */
contract ATWOPublicSale is
    Initializable,
    AccessControlUpgradeable,
    PausableUpgradeable,
    ReentrancyGuardUpgradeable,
    ATWOUpgradeProxyTimelock,
    IATWOPublicSale
{
    using SafeERC20 for IERC20;

    /*//////////////////////////////////////////////////////////////
                                CONSTANTS
    //////////////////////////////////////////////////////////////*/

    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");
    bytes32 public constant UNPAUSER_ROLE = keccak256("UNPAUSER_ROLE");

    /// @dev Grace period duration (365 days)
    uint64 public constant GRACE_PERIOD_DURATION = 365 days;

    /*//////////////////////////////////////////////////////////////
                                VARIABLES
    //////////////////////////////////////////////////////////////*/

    /// @dev ATWO token used for payments
    IERC20 public atwo;

    /// @dev Treasury receiving payment tokens directly
    address public treasury;

    /// @dev Sale window
    uint64 public startTime;
    /// @dev Sale window
    uint64 public endTime;

    /// @dev Deployment timestamp (unix seconds) - set during initialization
    uint64 public deploymentTime;

    /// @dev Hard cap on total purchased ATWO
    uint256 public hardCapAtwo;

    /// @dev Allowed stablecoins
    mapping(address => bool) public allowedToken;

    /// @dev Price per ATWO in payment token decimals
    mapping(address => uint256) public pricePerATWO;

    /// @dev Per-user purchased
    mapping(address => uint256) public purchasedAtwoByUser;

    /// @dev Global purchased
    uint256 public totalPurchasedAtwo;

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

    function initialize(address atwoToken, address admin) public initializer {
        if (atwoToken == address(0) || admin == address(0)) revert ZeroAddress();

        __AccessControl_init();
        __Pausable_init();
        __ReentrancyGuard_init();
        __ATWOUpgradeProxyTimelock_init(1 days);

        atwo = IERC20(atwoToken);
        deploymentTime = uint64(block.timestamp);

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
        if (status() == IATWOPublicSale.ATWOSaleStatus.Live) revert SaleLive();
        // Block changes after sale has started (prevents historical manipulation)
        // Allow setting times if they haven't been set yet (startTime == 0) or if sale hasn't started
        if (startTime != 0 && status() != IATWOPublicSale.ATWOSaleStatus.NotStarted) revert SaleAlreadyStarted();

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
        if (_treasury == address(0)) revert ZeroAddress();
        treasury = _treasury;
        emit TreasuryUpdated(_treasury);
    }

    function setUpgradeTimelockDelay(uint64 delay) external onlyRole(ADMIN_ROLE) {
        _setUpgradeTimelockDelay(delay);
    }

    function seed(uint256 amount) external onlyRole(ADMIN_ROLE) {
        atwo.safeTransferFrom(msg.sender, address(this), amount);

        emit Seed(amount);
    }

    function recover(address token, address to, uint256 amount) external onlyRole(ADMIN_ROLE) {
        if (to == address(0)) revert ZeroAddress();
        
        // Calculate grace period end from actual deployment time
        uint64 gracePeriodEnd = deploymentTime + GRACE_PERIOD_DURATION;
        
        // Ensure sufficient grace period has passed (365 days from deployment)
        if (block.timestamp < gracePeriodEnd) {
            revert GracePeriodNotPassed(uint64(block.timestamp), deploymentTime, gracePeriodEnd);
        }
        
        IERC20(token).safeTransfer(to, amount);

        emit Recover(token, to, amount);
    }

    /*//////////////////////////////////////////////////////////////
                               USER FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function buyToken(address paymentToken, uint256 amountPayment) external nonReentrant whenNotPaused {
        if (treasury == address(0)) revert TreasuryNotSet();
        if (status() != IATWOPublicSale.ATWOSaleStatus.Live) revert SaleNotLive();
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

        // Enforce sufficient ATWO balance
        uint256 availableAtwo = atwo.balanceOf(address(this));
        if (availableAtwo < purchased) {
            revert InsufficientAtwoBalance(purchased, availableAtwo);
        }

        // Update per-user and global purchased
        purchasedAtwoByUser[msg.sender] += purchased;
        totalPurchasedAtwo = newTotal;

        // Transfer funds directly to treasury
        IERC20(paymentToken).safeTransferFrom(msg.sender, treasury, amountPayment);
        atwo.safeTransfer(msg.sender, purchased);

        emit Purchased(msg.sender, paymentToken, amountPayment, purchased);
    }

    /*//////////////////////////////////////////////////////////////
                                 VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function status() public view returns (ATWOSaleStatus) {
        if (block.timestamp < startTime) return ATWOSaleStatus.NotStarted;
        if (block.timestamp <= endTime) return ATWOSaleStatus.Live;

        return ATWOSaleStatus.Ended;
    }

    function purchasedAtwo(address user) external view returns (uint256) {
        return purchasedAtwoByUser[user];
    }

    /*//////////////////////////////////////////////////////////////
                                 UUPS
    //////////////////////////////////////////////////////////////*/

    function _authorizeUpgrade(address newImplementation) internal override onlyRole(ADMIN_ROLE) {
        _checkTimelock(newImplementation);
    }
}


