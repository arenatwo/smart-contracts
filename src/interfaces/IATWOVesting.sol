// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title IATWOVesting
 * @notice Interface for the ATWOVesting contract
 */
interface IATWOVesting {

    /*//////////////////////////////////////////////////////////////
                                  STRUCTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Per-user vesting configuration
     * - startTime: timestamp when cliff starts
     * - cliffDuration: duration in seconds during which nothing vests
     * - vestingDuration: linear vesting duration in seconds after the cliff ends
     * - total: total tokens allocated to the user
     * - claimed: amount already claimed by the user
     */
    struct VestingSchedule {
        uint64 startTime;
        uint64 cliffDuration;
        uint64 vestingDuration;
        uint256 total;
        uint256 claimed;
    }

    /*//////////////////////////////////////////////////////////////
                                   ERRORS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Thrown when a critical address parameter is zero
     */
    error ZeroAddress();

    /**
     * @dev Thrown when provided schedule parameters are invalid
     * @param startTime Start timestamp (cliff start)
     * @param cliffDuration Cliff duration in seconds
     * @param vestingDuration Vesting duration in seconds
     */
    error InvalidSchedule(uint64 startTime, uint64 cliffDuration, uint64 vestingDuration);

    /**
     * @dev Thrown when a user tries to claim nothing
     */
    error NothingToClaim();

    /**
     * @dev Thrown when a zero amount is provided where non-zero is required
     */
    error AmountZero();

    /**
     * @dev Thrown when provided array parameters have mismatched lengths
     */
    error LengthMismatch();

    /*//////////////////////////////////////////////////////////////
                                    EVENTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Emitted when a vesting schedule is set/updated
     * @param user Address of the user
     * @param startTime Start timestamp
     * @param cliffDuration Cliff duration in seconds
     * @param vestingDuration Vesting duration in seconds
     * @param total Total allocation amount
     */
    event ScheduleUpdated(address indexed user, uint64 startTime, uint64 cliffDuration, uint64 vestingDuration, uint256 total);

    /**
     * @dev Emitted when a user claims vested tokens
     * @param user Address of the claimer
     * @param amount Amount claimed
     */
    event Claimed(address indexed user, uint256 amount);

    /**
     * @dev Emitted when tokens are deposited into the contract
     * @param amount Amount deposited
     */
    // Removed: seeding is performed by transferring tokens directly to the vesting contract address

    /**
     * @dev Emitted when tokens are recovered from the contract
     * @param to Recipient address
     * @param amount Amount recovered
     */
    event EmergencyWithdraw(address indexed to, uint256 amount);

    /*//////////////////////////////////////////////////////////////
                                  INITIALIZE
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Initialize the vesting contract and set dependencies
     * @param token ERC20 token being vested
     * @param admin Address that will be granted ADMIN/PAUSER roles
     */
    function initialize(address token, address admin) external;

    /*//////////////////////////////////////////////////////////////
                             ADMIN FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Pause sensitive functions
     */
    function pause() external;

    /**
     * @notice Unpause sensitive functions
     */
    function unpause() external;

    /**
     * @notice Set or update a user's vesting schedule
     * @param user Address of the user
     * @param startTime Start timestamp (cliff start)
     * @param cliffDuration Cliff duration in seconds (>= 0)
     * @param vestingDuration Linear vesting duration in seconds (> 0)
     * @param total Total allocation amount
     */
    function setSchedule(address user, uint64 startTime, uint64 cliffDuration, uint64 vestingDuration, uint256 total) external;

    /**
     * @notice Set or update multiple users' vesting schedules in batch
     * @dev All arrays must have the same length
     * @param users Array of user addresses
     * @param startTimes Array of start timestamps (cliff start)
     * @param cliffDurations Array of cliff durations in seconds (>= 0)
     * @param vestingDurations Array of linear vesting durations in seconds (> 0)
     * @param totals Array of total allocation amounts
     */
    function setScheduleBatch(
        address[] calldata users,
        uint64[] calldata startTimes,
        uint64[] calldata cliffDurations,
        uint64[] calldata vestingDurations,
        uint256[] calldata totals
    ) external;

    /**
     * @notice Deposit tokens for future claims
     * @param amount Amount to deposit
     */
    // Removed: seeding is performed via ERC20 transfer to the contract address

    /**
     * @notice Recover tokens from the contract
     * @param to Recipient address
     * @param amount Amount to recover
     */
    function emergencyWithdraw(address to, uint256 amount) external;

    /*//////////////////////////////////////////////////////////////
                              EXTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Claim currently vested tokens
     * @dev Reverts with NothingToClaim if nothing available
     */
    function claim() external;

    /*//////////////////////////////////////////////////////////////
                                 VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/


    /**
     * @notice Compute claimable (unlocked - claimed) amount for a user now
     * @param user Address of the user
     * @return claimableAmount Amount available to claim
     */
    function getClaimableAmount(address user) external view returns (uint256 claimableAmount);

    /**
     * @notice Compute total unlocked amount for a user at a given timestamp
     * @param user Address of the user
     * @param timestamp Timestamp to evaluate at
     * @return unlockedAmount Total unlocked amount as of timestamp
     */
    function getUnlockedAmount(address user, uint64 timestamp) external view returns (uint256 unlockedAmount);
}



