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
     * @param tournamentId Tournament identifier
     * @param startTime Start timestamp (unix seconds)
     * @param endTime End timestamp (unix seconds)
     */
    error InvalidTournamentWindow(bytes32 tournamentId, uint64 startTime, uint64 endTime);

    /**
     * @dev Thrown when membership NFT is not configured for the (franchiseId, tournamentId)
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     */
    error MembershipNftNotSet(bytes32 franchiseId, bytes32 tournamentId);

    /**
     * @dev Thrown when the caller already has an active membership
     * @param user Address of the user
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     */
    error AlreadyMember(address user, bytes32 franchiseId, bytes32 tournamentId);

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
     * @param franchiseId Franchise identifier
     */
    error TreasuryNotSet(bytes32 franchiseId);

    /**
     * @dev Thrown when a tournament window is not scheduled
     * @param tournamentId Tournament identifier
     */
    error TournamentNotScheduled(bytes32 tournamentId);

    /**
     * @dev Thrown when staking is attempted outside the tournament window
     * @param tournamentId Tournament identifier
     * @param startTime Start timestamp (unix seconds)
     * @param endTime End timestamp (unix seconds)
     * @param timestamp Current timestamp (unix seconds)
     */
    error TournamentNotActive(bytes32 tournamentId, uint64 startTime, uint64 endTime, uint64 timestamp);

    /**
     * @dev Thrown when the caller doesn't hold a required membership NFT
     * @param user Address of the user
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     */
    error NoMembership(address user, bytes32 franchiseId, bytes32 tournamentId);

    /**
     * @dev Thrown when unstaking is attempted while the tournament is in progress
     * @param tournamentId Tournament identifier
     * @param startTime Start timestamp (unix seconds)
     * @param endTime End timestamp (unix seconds)
     * @param timestamp Current timestamp (unix seconds)
     */
    error TournamentInProgress(bytes32 tournamentId, uint64 startTime, uint64 endTime, uint64 timestamp);

    /**
     * @dev Thrown when the caller has no stake to withdraw
     * @param user Address of the user
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     */
    error NoStake(address user, bytes32 franchiseId, bytes32 tournamentId);

    /**
     * @dev Thrown when the requested unstake amount exceeds staked balance
     * @param user Address of the user
     * @param requested Requested amount
     * @param available Available amount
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
    event FranchiseTreasuryUpdated(bytes32 indexed franchiseId, address treasury);

    /**
     * @dev Emitted when a membership NFT is set/updated for a franchise+tournament
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     * @param nft Membership NFT contract address
     */
    event MembershipNftUpdated(bytes32 indexed franchiseId, bytes32 indexed tournamentId, address nft);

    /**
     * @dev Emitted when a tournament window is updated
     * @param tournamentId Tournament identifier
     * @param startTime Start timestamp (unix seconds)
     * @param endTime End timestamp (unix seconds)
     */
    event TournamentWindowUpdated(bytes32 indexed tournamentId, uint64 startTime, uint64 endTime);

    /**
     * @dev Emitted when a user stakes ATWO
     * @param user The staker address
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     * @param amount Net amount staked (after fee)
     */
    event Staked(address indexed user, bytes32 franchiseId, bytes32 tournamentId, uint256 amount);

    /**
     * @dev Emitted when a user unstakes ATWO
     * @param user The unstaker address
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     * @param amount Amount unstaked
     */
    event Unstaked(address indexed user, bytes32 franchiseId, bytes32 tournamentId, uint256 amount);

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
    function setFranchiseTreasury(bytes32 franchiseId, address treasury) external;

    /**
     * @dev Set the membership NFT contract for a franchise+tournament
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     * @param nft Membership NFT contract address
     */
    function setMembershipNft(bytes32 franchiseId, bytes32 tournamentId, address nft) external;

    /**
     * @dev Set tournament window (applies to all franchises for given tournament)
     * @param tournamentId Tournament identifier
     * @param startTime Start timestamp (unix seconds)
     * @param endTime End timestamp (unix seconds)
     * @notice Emits {TournamentWindowUpdated}
     */
    function setTournamentWindow(bytes32 tournamentId, uint64 startTime, uint64 endTime) external;

    /**
     * @dev Get the amount of ATWO staked by a user in a franchise+tournament
     * @param user The address of the user
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     * @return amount The staked amount
     */
    function getUserStaked(address user, bytes32 franchiseId, bytes32 tournamentId) external view returns (uint256 amount);

    /**
     * @dev Stake ATWO into the Staking contract for a specific franchise and tournament
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     * @param amount Amount of ATWO to stake
     *
     * @notice Requires caller to hold a membership NFT for (franchiseId, tournamentId)
     * @notice Emits {Staked}
     */
    function stake(bytes32 franchiseId, bytes32 tournamentId, uint256 amount) external;

    /**
     * @dev Unstake previously staked ATWO
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     * @param amount Amount to unstake (0 to unstake all)
     *
     * @notice Emits {Unstaked}
     */
    function unstake(bytes32 franchiseId, bytes32 tournamentId, uint256 amount) external;

    /**
     * @dev Unstake all previously staked ATWO for a franchise+tournament
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     *
     * @notice Emits {Unstaked}
     */
    function unstakeAll(bytes32 franchiseId, bytes32 tournamentId) external;

    /**
     * @dev Purchase membership NFT for a specific franchise and tournament
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     *
     * @notice Payment is made in the configured stable token to the franchise treasury
     */
    function purchaseMembership(bytes32 franchiseId, bytes32 tournamentId) external;
}


