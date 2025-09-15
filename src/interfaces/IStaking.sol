// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title IStaking
 * @dev Interface surface for Staking contract events (MVP Season 1)
 */
interface IStaking {

    /*//////////////////////////////////////////////////////////////
                              CUSTOM ERRORS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Thrown when a provided address is the zero address
     */
    error AddressZero();

    /**
     * @dev Thrown when provided tournament window is invalid (start >= end)
     */
    error InvalidTournamentWindow(uint256 tournamentId, uint64 startTime, uint64 endTime);

    /**
     * @dev Thrown when membership NFT is not configured for the (franchiseId, tournamentId)
     */
    error MembershipNftNotSet(uint256 franchiseId, uint256 tournamentId);

    /**
     * @dev Thrown when the caller already has an active membership
     */
    error AlreadyMember(address user, uint256 franchiseId, uint256 tournamentId);

    /**
     * @dev Thrown when the stable token address is not set
     */
    error StableTokenNotSet();

    /**
     * @dev Thrown when the global membership price is not set (> 0)
     */
    error MembershipPriceNotSet();

    /**
     * @dev Thrown when a franchise treasury is not configured
     */
    error TreasuryNotSet(uint256 franchiseId);

    /**
     * @dev Thrown when a tournament window is not scheduled
     */
    error TournamentNotScheduled(uint256 tournamentId);

    /**
     * @dev Thrown when staking is attempted outside the tournament window
     */
    error TournamentNotActive(uint256 tournamentId, uint64 startTime, uint64 endTime, uint64 timestamp);

    /**
     * @dev Thrown when the caller doesn't hold a required membership NFT
     */
    error NoMembership(address user, uint256 franchiseId, uint256 tournamentId);

    /**
     * @dev Thrown when unstaking is attempted while the tournament is in progress
     */
    error TournamentInProgress(uint256 tournamentId, uint64 startTime, uint64 endTime, uint64 timestamp);

    /**
     * @dev Thrown when the caller has no stake to withdraw
     */
    error NoStake(address user, uint256 franchiseId, uint256 tournamentId);

    /**
     * @dev Thrown when the requested unstake amount exceeds staked balance
     */
    error InsufficientStaked(address user, uint256 requested, uint256 available);
    
    /*//////////////////////////////////////////////////////////////
                              EVENTS
    //////////////////////////////////////////////////////////////*/


    /**
     * @dev Emitted when the stable token used for payments is updated
     * @param token Stable token address
     */
    event StableTokenUpdated(address token);

    /**
     * @dev Emitted when the global membership price in stable token is updated
     * @param priceStable New global price in stable token
     */
    event MembershipPriceStableUpdated(uint256 priceStable);

    /**
     * @dev Emitted when a franchise treasury is updated
     * @param franchiseId Franchise identifier
     * @param treasury New treasury address
     */
    event FranchiseTreasuryUpdated(uint256 indexed franchiseId, address treasury);

    /**
     * @dev Emitted when a membership NFT is set/updated for a franchise+tournament
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     * @param nft Membership NFT contract address
     */
    event MembershipNftUpdated(uint256 indexed franchiseId, uint256 indexed tournamentId, address nft);

    /**
     * @dev Emitted when a tournament window is updated
     * @param tournamentId Tournament identifier
     * @param startTime Start timestamp (unix seconds)
     * @param endTime End timestamp (unix seconds)
     */
    event TournamentWindowUpdated(uint256 indexed tournamentId, uint64 startTime, uint64 endTime);

    /**
     * @dev Emitted when a user stakes ATWO
     * @param user The staker address
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     * @param amount Net amount staked (after fee)
     */
    event Staked(address indexed user, uint256 franchiseId, uint256 tournamentId, uint256 amount);

    /**
     * @dev Emitted when a user unstakes ATWO
     * @param user The unstaker address
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     * @param amount Amount unstaked
     */
    event Unstaked(address indexed user, uint256 franchiseId, uint256 tournamentId, uint256 amount);

    /*//////////////////////////////////////////////////////////////
                               INITIALIZE
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Initialize the contract
     * @param _stakingToken ERC20 token used for staking operations
     * @param _stableToken ERC20 token used for membership payments
     * @param admin Address to be granted administrative roles
     * @notice Should be invoked once on the proxy to set initial configuration and roles
     */
    function initialize(address _stakingToken, address _stableToken, address admin) external;

    /*//////////////////////////////////////////////////////////////
                           EXTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Pause contract operations.
     * @notice Only callable by accounts with PAUSER_ROLE
     */
    function pause() external;

    /**
     * @dev Unpause contract operations.
     * @notice Only callable by accounts with UNPAUSER_ROLE
     */
    function unpause() external;

    /**
     * @dev Set the stable token used to pay memberships
     * @param token ERC20 stable token address
     */
    function setStableToken(address token) external;

    /**
     * @dev Set the global membership price in stable token
     * @param priceStable Price denominated in the configured stable token
     */
    function setMembershipPriceStable(uint256 priceStable) external;

    /**
     * @dev Set the treasury address for a franchise
     * @param franchiseId Franchise identifier
     * @param treasury Treasury address
     * @notice Emits {FranchiseTreasuryUpdated}
     */
    function setFranchiseTreasury(uint256 franchiseId, address treasury) external;

    /**
     * @dev Set the membership NFT contract for a franchise+tournament
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     * @param nft Membership NFT contract address
     */
    function setMembershipNft(uint256 franchiseId, uint256 tournamentId, address nft) external;

    /**
     * @dev Set tournament window (applies to all franchises for given tournament)
     * @param tournamentId Tournament identifier
     * @param startTime Start timestamp (unix seconds)
     * @param endTime End timestamp (unix seconds)
     * @notice Emits {TournamentWindowUpdated}
     */
    function setTournamentWindow(uint256 tournamentId, uint64 startTime, uint64 endTime) external;

    /**
     * @dev Get the amount of ATWO staked by a user in a franchise+tournament
     * @param user The address of the user
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     * @return amount The staked amount
     */
    function getUserStaked(address user, uint256 franchiseId, uint256 tournamentId) external view returns (uint256 amount);

    /**
     * @dev Stake ATWO into the Staking contract for a specific franchise and tournament
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     * @param amount Amount of ATWO to stake
     *
     * @notice Requires caller to hold a membership NFT for (franchiseId, tournamentId)
     * @notice Emits {Staked}
     */
    function stake(uint256 franchiseId, uint256 tournamentId, uint256 amount) external;

    /**
     * @dev Unstake previously staked ATWO
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     * @param amount Amount to unstake (0 to unstake all)
     *
     * @notice Emits {Unstaked}
     */
    function unstake(uint256 franchiseId, uint256 tournamentId, uint256 amount) external;

    /**
     * @dev Unstake all previously staked ATWO for a franchise+tournament
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     *
     * @notice Emits {Unstaked}
     */
    function unstakeAll(uint256 franchiseId, uint256 tournamentId) external;

    /**
     * @dev Purchase membership NFT for a specific franchise and tournament
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     *
     * @notice Payment is made in the configured stable token to the franchise treasury
     */
    function purchaseMembership(uint256 franchiseId, uint256 tournamentId) external;
}


