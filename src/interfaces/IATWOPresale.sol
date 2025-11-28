// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

/**
 * @title IATWOPresale
 * @notice Interface for the ATWOPresale contract
 */
interface IATWOPresale {

    /*//////////////////////////////////////////////////////////////
                              STRUCTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Sale lifecycle states
     */
    enum ATWOSaleStatus { NotStarted, Live, Ended, Finalized }

    /*//////////////////////////////////////////////////////////////
                                 ERRORS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Thrown when provided sale window is invalid
     * @param startTime Start timestamp (unix seconds)
     * @param endTime End timestamp (unix seconds)
     */
    error InvalidTimes(uint64 startTime, uint64 endTime);

    /**
     * @dev Thrown when attempting an action not allowed while sale is live
     */
    error SaleLive();

    /**
     * @dev Thrown when attempting to modify sale times after sale has started
     */
    error SaleAlreadyStarted();

    /**
     * @dev Thrown when sale is not currently live
     */
    error SaleNotLive();

    /**
     * @dev Thrown when token is not allowed for contribution
     * @param token Address of the token
     */
    error TokenNotAllowed(address token);

    /**
     * @dev Thrown when a zero amount is provided
     */
    error AmountZero();

    /**
     * @dev Thrown when a zero address is provided
     */
    error ZeroAddress();

    /**
     * @dev Thrown when price for a token is zero/not set
     * @param token Address of the token
     */
    error PriceZero(address token);

    /**
     * @dev Thrown when computed purchased amount is zero due to precision/amount
     */
    error TooSmallPurchase();
    
    /**
     * @dev Thrown when hard cap would be exceeded
     * @param attemptedTotal Attempted total
     * @param hardCapAtwo Hard cap in ATWO units
     */
    error HardCapExceeded(uint256 attemptedTotal, uint256 hardCapAtwo);

    /*//////////////////////////////////////////////////////////////
                                  EVENTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Emitted on successful contribution
     * @param user Address of the contributor
     * @param token Address of the token
     * @param amountToken Amount of token contributed
     * @param purchasedAtwo Amount of ATWO purchased
     */
    event Contributed(address indexed user, address indexed token, uint256 amountToken, uint256 purchasedAtwo);
    
    /**
     * @dev Emitted when times are updated
     * @param startTime Start timestamp (unix seconds)
     * @param endTime End timestamp (unix seconds)
     */
    event TimesUpdated(uint64 startTime, uint64 endTime);

    /**
     * @dev Emitted when hard cap is updated
     * @param hardCapAtwo Hard cap in ATWO units
     */
    event HardCapUpdated(uint256 hardCapAtwo);

    /**
     * @dev Emitted when token allowlist flag changes
     * @param token Address of the token
     * @param allowed Whether the token is allowed (true) or not (false)
     */
    event TokenAllowed(address indexed token, bool allowed);

    /**
     * @dev Emitted when price per ATWO is updated for a token
     * @param token Address of the token
     * @param pricePerATWO Price per 1 ATWO expressed in token decimals
     */
    event TokenPriceUpdated(address indexed token, uint256 pricePerATWO);

    /**
     * @dev Emitted when treasury is updated
     * @param treasury Address of the treasury
     */
    event TreasuryUpdated(address treasury);

    /*//////////////////////////////////////////////////////////////
                                INITIALIZE
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Initialize the presale contract and set the admin role
     * @param admin Address that will be granted ADMIN_ROLE and authorized to manage parameters
     */
    function initialize(address admin) external;

    /*//////////////////////////////////////////////////////////////
                        EXTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Pause contributions and sensitive functions
     */
    function pause() external;

    /**
     * @notice Unpause contributions and sensitive functions
     */
    function unpause() external;

    /**
     * @notice Set the sale window
     * @param _startTime Start timestamp (unix seconds)
     * @param _endTime End timestamp (unix seconds)
     * @dev Reverts with InvalidTimes if start >= end; reverts with SaleLive if called while sale is Live; reverts with SaleAlreadyStarted if sale has started
     */
    function setTimes(uint64 _startTime, uint64 _endTime) external;

    /**
     * @notice Set the hard cap in ATWO units for the presale
     * @param _hardCapAtwo New hard cap in ATWO units
     */
    function setHardCapAtwo(uint256 _hardCapAtwo) external;

    /**
     * @notice Allow or disallow a contribution token
     * @param token Address of the token
     * @param allowed Whether the token is allowed (true) or not (false)
     */
    function setTokenAllowed(address token, bool allowed) external;

    /**
     * @notice Set price per 1 ATWO for an allowed token
     * @param token Address of the allowed token
     * @param _pricePerATWO Price per 1 ATWO expressed in token decimals
     * @dev Reverts with TokenNotAllowed if the token is not allowed
     */
    function setTokenPrice(address token, uint256 _pricePerATWO) external;

    /**
     * @notice Set the treasury address that will receive contributions immediately (if set)
     * @param _treasury Address of the treasury (can be zero to keep funds in-contract)
     */
    function setTreasury(address _treasury) external;

    /**
     * @notice Get the current lifecycle status of the sale
     * @return current sale lifecycle status
     */
    function status() external view returns (ATWOSaleStatus);

    /**
     * @notice Contribute with an allowed stable token during the live sale window
     * @param paymentToken Address of an allowed stable token
     * @param amountPayment Amount of payment token to contribute
     * @dev Reverts with SaleNotLive, TokenNotAllowed, AmountZero, PriceZero, TooSmallPurchase, HardCapExceeded
     */
    function contributeToken(address paymentToken, uint256 amountPayment) external;

    /**
     * @notice Get the total ATWO purchased by a user across contributions
     * @param user Address of the contributor
     * @return total ATWO purchased by user across contributions
     */
    function purchasedAtwo(address user) external view returns (uint256);

    /**
     * @notice Set the timelock delay for upgrades
     * @param delay Delay in seconds
     * @dev Upgrades can only be performed if enough time has passed since the last upgrade
     */
    function setUpgradeTimelockDelay(uint64 delay) external;
}


