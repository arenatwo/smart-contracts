// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title IATWOOGPassSale
 * @dev Interface for the ATWOOGPassSale contract
 */
interface IATWOOGPassSale {

    /*//////////////////////////////////////////////////////////////
                                  STRUCTS & ENUMS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Pass types
     */
    enum PassType { Champion, Pro, Rookie }

    /*//////////////////////////////////////////////////////////////
                                   ERRORS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Thrown when a provided address is the zero address
     */
    error AddressZero();

    /**
     * @dev Thrown when a provided amount is zero
     */
    error AmountZero();

    /**
     * @dev Thrown when a provided token is not allowed
     * @param token Address of the token
     */
    error TokenNotAllowed(address token);

    /**
     * @dev Thrown when a provided price is zero
     * @param token Address of the token
     */
    error PriceZero(address token);

    /**
     * @dev Thrown when a provided pass type is sold out
     * @param passType Pass type
     */
    error SoldOut(PassType passType);

    /**
     * @dev Thrown when a provided pass type is not open for sale
     * @param passType Pass type
     */
    error NotOpenForType(PassType passType);

    /*//////////////////////////////////////////////////////////////
                                   EVENTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Emitted when a token is allowed
     * @param token Address of the token
     * @param allowed Whether the token is allowed (true) or not (false)
     */
    event TokenAllowed(address indexed token, bool allowed);

    /**
     * @dev Emitted when a price is set
     * @param token Address of the token
     * @param passType Pass type
     * @param price Price
     */
    event PriceSet(address indexed token, PassType indexed passType, uint256 price);

    /**
     * @dev Emitted when a supply is set
     * @param passType Pass type
     * @param supply Supply
     */
    event SupplySet(PassType indexed passType, uint256 supply);

    /**
     * @dev Emitted when a sale start time is set for a pass type
     * @param passType Pass type
     * @param startTime Start timestamp (unix seconds)
     */
    event StartTimeSet(PassType indexed passType, uint64 startTime);

    /**
     * @dev Emitted when a purchase is made
     * @param buyer Address of the buyer
     * @param passType Pass type
     * @param paymentToken Address of the payment token
     * @param price Price
     */
    event Purchased(address indexed buyer, PassType indexed passType, address indexed paymentToken, uint256 price);

    /*//////////////////////////////////////////////////////////////
                                   INITIALIZE
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Initializes the ATWOOGPassSale contract
     * @param ogPassNft Address of the ATWOOGPass contract
     * @param admin Address of the admin
     */
    function initialize(address ogPassNft, address admin) external;

    /*//////////////////////////////////////////////////////////////
                                   FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Sets a token to be allowed
     * @param token Address of the token
     * @param allowed Whether the token is allowed (true) or not (false)
     */
    function setTokenAllowed(address token, bool allowed) external;

    /**
     * @dev Sets a price
     * @param token Address of the token
     * @param passType Pass type
     * @param price Price
     */
    function setPrice(address token, PassType passType, uint256 price) external;

    /**
     * @dev Sets a supply
     * @param passType Pass type
     * @param supply Supply
     */
    function setSupply(PassType passType, uint256 supply) external;

    /**
     * @dev Sets the sale start time for a pass type
     * @param passType Pass type
     * @param startTime Start timestamp (unix seconds)
     */
    function setStartTime(PassType passType, uint64 startTime) external;

    /**
     * @dev Buys a pass
     * @param paymentToken Address of the payment token
     * @param passType Pass type
     */
    function buy(address paymentToken, PassType passType) external;
}
