// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

/**
 * @title IATWODistributor
 * @notice Interface for the ATWODistributor contract 
 */
interface IATWODistributor {

    /*//////////////////////////////////////////////////////////////
                                  ERRORS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Thrown when claim is attempted before TGE or when TGE is unset (zero)
     * @param nowTs Current timestamp (unix seconds)
     * @param tgeTs TGE timestamp (unix seconds)
     */ 
    error NotTGE(uint64 nowTs, uint64 tgeTs);

    /**
     * @dev Thrown when a user attempts to claim with zero claimable amount
     */
    error NothingToClaim();

    /**
     * @dev Thrown when a zero address is provided for a critical parameter
     */
    error ZeroAddress();

    /**
     * @dev Thrown when recover is attempted before the grace period has passed
     * @param nowTs Current timestamp (unix seconds)
     * @param deploymentTs Deployment timestamp (unix seconds) - actual deployment time
     * @param gracePeriodEnd Grace period end timestamp (unix seconds) - when recover becomes available (deploymentTs + 365 days)
     */
    error GracePeriodNotPassed(uint64 nowTs, uint64 deploymentTs, uint64 gracePeriodEnd);

    /*//////////////////////////////////////////////////////////////
                                  EVENTS
    //////////////////////////////////////////////////////////////*/
    
    /**
     * @dev Emitted when a user successfully claims ATWO from the distributor
     * @param user Address of the claimer
     * @param amount Amount of ATWO claimed
     */
    event Claimed(address indexed user, uint256 amount);

    /**
     * @dev Emitted when the TGE timestamp is updated by an admin
     * @param tgeTimestamp New TGE timestamp (unix seconds)
     */
    event TgeUpdated(uint64 tgeTimestamp);

    /**
     * @dev Emitted when ATWO is seeded
     * @param amount Amount of ATWO seeded
     */
    event Seed(uint256 amount);

    /**
     * @dev Emitted when tokens are recovered
     * @param to Address to recover tokens to
     * @param amount Amount of tokens recovered
     */
    event Recover(address indexed to, uint256 amount);

    /*//////////////////////////////////////////////////////////////
                                INITIALIZE
    //////////////////////////////////////////////////////////////*/

    /**
     * @notice Initialize the distributor contract and set dependencies
     * @param atwo Address of the ATWO token used for claims
     * @param presale Address of the Presale contract providing purchased amounts
     * @param admin Address that will be granted ADMIN_ROLE and authorized to manage TGE and funds
     */
    function initialize(address atwo, address presale, address admin) external;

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
     * @notice Set the TGE timestamp to enable claims
     * @param ts New TGE timestamp (unix seconds)
     */
    function setTgeTimestamp(uint64 ts) external;

    /**
     * @notice Deposit ATWO into the distributor for future claims
     * @param amount Amount of ATWO to deposit
     */
    function seed(uint256 amount) external;

    /**
     * @notice Recover leftover ATWO from the contract
     * @param to Recipient address
     * @param amount Amount to recover
     */
    function recover(address to, uint256 amount) external;

    /**
     * @notice Claim ATWO at/after the configured TGE timestamp
     * @dev Reverts if TGE not reached or nothing claimable
     */
    function claim() external;

    /**
     * @notice Get the currently claimable amount for a user
     * @param user Address of the user
     * @return amount of ATWO currently claimable by user
     */
    function claimable(address user) external view returns (uint256);

    /**
     * @notice Set the timelock delay for upgrades
     * @param delay Delay in seconds
     * @dev Upgrades can only be performed if enough time has passed since the last upgrade
     */
    function setUpgradeTimelockDelay(uint64 delay) external;
}


