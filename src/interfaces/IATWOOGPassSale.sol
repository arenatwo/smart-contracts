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
    enum PassType { Rookie, Pro, Champion }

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

    /**
     * @dev Thrown when insufficient VRF fee is provided
     */
    error InsufficientVrfFee();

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
     * @dev Emitted when the treasury wallet is set
     * @param oldTreasury Previous treasury wallet address
     * @param newTreasury New treasury wallet address
     */
    event TreasuryWalletSet(address indexed oldTreasury, address indexed newTreasury);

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
     * @param rookie Address of the Rookie pass
     * @param pro Address of the Pro pass
     * @param champion Address of the Champion pass
     * @param admin Address of the admin
     */
    function initialize(address rookie, address pro, address champion, address admin) external;

    /*//////////////////////////////////////////////////////////////
                            ADMIN FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Pauses the contract
     */
    function pause() external;

    /**
     * @dev Unpauses the contract
     */
    function unpause() external;    

    /**
     * @dev Sets a token to be allowed
     * @param token Address of the token
     * @param allowed Whether the token is allowed (true) or not (false)
     */
    function setTokenAllowed(address token, bool allowed) external;

    /**
     * @dev Sets the unified price for a pass type (independent of payment token)
     * @param passType Pass type
     * @param price Price
     */
    function setPrice(PassType passType, uint256 price) external;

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
     * @dev Sets the treasury wallet address
     * @param treasury Address of the treasury wallet
     */
    function setTreasuryWallet(address treasury) external;

    /*//////////////////////////////////////////////////////////////
                            EXTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Buys a pass
     * @param paymentToken Address of the payment token
     * @param passType Pass type
     */
    function buy(address paymentToken, PassType passType) external payable;

    /*//////////////////////////////////////////////////////////////
                                VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Returns the remaining supply for a given pass type
     * @param passType Pass type
     * @return remaining Remaining supply
     */
    function remainingSupplyOf(PassType passType) external view returns (uint256);
    
    /**
     * @dev Returns the start time for a given pass type
     * @param passType Pass type
     * @return startTime Start timestamp
     */
    function startTimeOf(PassType passType) external view returns (uint64);

    /**
     * @dev Returns the price for a given pass type and payment token
     * @param passType Pass type
     * @return price Price
     */
    function priceOf(PassType passType) external view returns (uint256);  

    /**
     * @dev Returns the sale configuration snapshot for a given pass and payment token
     * @param passType Pass type to query (Rookie, Pro, Champion)
     * @return remaining Remaining supply
     * @return startTime Start timestamp
     * @return price Price for the provided payment token
     */
    function getPassConfig(PassType passType) external view returns (uint256 remaining, uint64 startTime, uint256 price);

    /**
     * @dev Calculate the total native (ETH) value recommended to send with `buy` (VRF fee + safety margin)
     * @param passType The type of pass to purchase
     * @param gasPrice Gas price for VRF cost estimation (0 to use default)
     * @return totalCost Recommended ETH including safety margin (0 for Champion)
     */
    function calculateTotalCost(PassType passType, uint256 gasPrice) external view returns (uint256 totalCost);


}
