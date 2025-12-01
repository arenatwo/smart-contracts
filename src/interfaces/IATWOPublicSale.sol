// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

/**
 * @title IATWOPublicSale
 * @notice Interface for the ATWOPublicSale contract 
 */
interface IATWOPublicSale {

    /*//////////////////////////////////////////////////////////////
                                  STRUCTS & ENUMS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Sale lifecycle states
     */
    enum ATWOSaleStatus { NotStarted, Live, Ended }

    /*//////////////////////////////////////////////////////////////
                                   ERRORS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Thrown when sale is not live (either not started or ended)
     */
    error SaleNotLive();

    /**
     * @dev Thrown when sale is currently live
     */
    error SaleLive();

    /**
     * @dev Thrown when sale has already started
     */
    error SaleAlreadyStarted();

    /**
     * @dev Thrown when times are invalid
     * @param startTime Start timestamp
     * @param endTime End timestamp
     */
    error InvalidTimes(uint64 startTime, uint64 endTime);

    /**
     * @dev Thrown when token is not allowed
     * @param token Address of the token
     */
    error TokenNotAllowed(address token);

    /**
     * @dev Thrown when amount is zero
     */
    error AmountZero();

    /**
     * @dev Thrown when price is zero
     * @param token Address of the token
     */
    error PriceZero(address token);

    /**
     * @dev Thrown when purchase is too small
     */
    error TooSmallPurchase();

    /**
     * @dev Thrown when hard cap is exceeded
     * @param attemptedTotal Attempted total
     * @param hardCapAtwo Hard cap in ATWO units
     */
    error HardCapExceeded(uint256 attemptedTotal, uint256 hardCapAtwo);

    /**
     * @dev Thrown when a zero address is provided for a critical parameter
     */
    error ZeroAddress();

    /**
     * @dev Thrown when inventory is insufficient
     * @param requestedAtwo Requested ATWO
     * @param availableAtwo Available ATWO
     */
    error InsufficientAtwoBalance(uint256 requestedAtwo, uint256 availableAtwo);

    /**
     * @dev Thrown when grace period has not passed
     * @param currentTime Current timestamp
     * @param deploymentTime Deployment timestamp
     * @param gracePeriodEnd Grace period end timestamp
     */
    error GracePeriodNotPassed(uint64 currentTime, uint64 deploymentTime, uint64 gracePeriodEnd);

    /**
     * @dev Thrown when treasury is not set
     */
    error TreasuryNotSet();

    /*//////////////////////////////////////////////////////////////
                                    EVENTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Emitted cuando un usuario compra ATWO
     */
    event Purchased(address indexed user, address indexed paymentToken, uint256 amountPayment, uint256 purchasedAtwo);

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
     * @dev Emitted when token is allowed
     * @param token Address of the token
     * @param allowed Whether the token is allowed (true) or not (false)
     */
    event TokenAllowed(address indexed token, bool allowed);

    /**
     * @dev Emitted when token price is updated
     * @param token Address of the token
     * @param pricePerATWO Price per 1 ATWO expressed in token decimals
     */
    event TokenPriceUpdated(address indexed token, uint256 pricePerATWO);

    /**
     * @dev Emitted when treasury is updated
     * @param treasury Treasury address
     */
    event TreasuryUpdated(address treasury);

    /**
     * @dev Emitted when ATWO is seeded
     * @param amount Amount of ATWO seeded
     */
    event Seed(uint256 amount);

    /**
     * @dev Emitted when tokens are recovered
     * @param token Address of the token
     * @param to Address to recover tokens to
     * @param amount Amount of tokens recovered
     */
    event Recover(address indexed token, address indexed to, uint256 amount);

    /*//////////////////////////////////////////////////////////////
                                   INITIALIZE
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Initialize the public sale contract
     */
    function initialize(address atwoToken, address admin) external;

    /*//////////////////////////////////////////////////////////////
                              ADMIN FUNCTIONS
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
     * @notice Set the sale time window
     * @param _startTime Start timestamp (unix seconds)
     * @param _endTime End timestamp (unix seconds)
     */
    function setTimes(uint64 _startTime, uint64 _endTime) external;

    /**
     * @notice Set the hard cap in ATWO units
     * @param _hardCapAtwo Hard cap in ATWO units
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
     */
    function setTokenPrice(address token, uint256 _pricePerATWO) external;

    /**
     * @notice Set treasury address to receive payments
     * @param treasury Treasury address
     */
    function setTreasury(address treasury) external;

    /**
     * @dev Set the upgrade timelock delay
     * @param delay Delay in seconds
     */
    function setUpgradeTimelockDelay(uint64 delay) external;

    /**
     * @notice Seed the contract with ATWO
     * @param amount Amount of ATWO to seed
     */
    function seed(uint256 amount) external;

    /**
     * @notice Recover tokens from the contract
     * @param token Address of the token
     * @param to Address to recover tokens to
     * @param amount Amount of tokens to recover
     */
    function recover(address token, address to, uint256 amount) external;

    /*//////////////////////////////////////////////////////////////
                               USER FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Buy ATWO with a payment token
     * @param paymentToken Address of the payment token
     * @param amountPayment Amount of payment token to use
     */
    function buyToken(address paymentToken, uint256 amountPayment) external;

    /*//////////////////////////////////////////////////////////////
                                 VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Get the current lifecycle status of the sale
     */
    function status() external view returns (ATWOSaleStatus);

    /**
     * @notice Get the amount of ATWO purchased by a user
     */
    function purchasedAtwo(address user) external view returns (uint256);
}


