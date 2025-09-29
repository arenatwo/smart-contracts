// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title IVoting
 * @dev Interface for the Voting contract.
 */
interface IVoting {

    /*//////////////////////////////////////////////////////////////
                              CUSTOM ERRORS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Thrown when a provided address is the zero address
     */
    error AddressZero();

    /**
     * @dev Thrown when a poll is not open for voting
     * @param tournamentId Tournament identifier
     * @param matchId Match identifier
     * @param pollId Poll identifier
     */
    error PollNotOpen(bytes32 tournamentId, bytes32 matchId, bytes32 pollId);

    /**
     * @dev Thrown when price per vote is not configured for the poll
     * @param tournamentId Tournament identifier
     * @param matchId Match identifier
     * @param pollId Poll identifier
     */
    error PricePerVoteNotSet(bytes32 tournamentId, bytes32 matchId, bytes32 pollId);

    /**
     * @dev Thrown when the number of votes requested is zero
     * @param votes Number of votes requested
     */
    error InvalidVoteCount(uint256 votes);

    /**
     * @dev Thrown when a poll option is not enabled
     * @param tournamentId Tournament identifier
     * @param matchId Match identifier
     * @param pollId Poll identifier
     * @param optionId Option identifier
     */
    error OptionNotEnabled(bytes32 tournamentId, bytes32 matchId, bytes32 pollId, bytes32 optionId);

    /*//////////////////////////////////////////////////////////////
                                  EVENTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Emitted when the treasury address is updated
     * @param treasury New treasury address
     */
    event TreasuryUpdated(address treasury);

    /**
     * @dev Emitted when price per vote is updated for a poll
     * @param tournamentId Tournament identifier
     * @param matchId Match identifier
     * @param pollId Poll identifier
     * @param pricePerVote New price per vote (denominated in ATWO smallest units)
     */
    event PricePerVoteUpdated(bytes32 indexed tournamentId, bytes32 indexed matchId, bytes32 indexed pollId, uint256 pricePerVote);

    /**
     * @dev Emitted when a poll is opened for voting
     * @param tournamentId Tournament identifier
     * @param matchId Match identifier
     * @param pollId Poll identifier
     */
    event PollOpened(bytes32 indexed tournamentId, bytes32 indexed matchId, bytes32 indexed pollId);

    /**
     * @dev Emitted when a poll is closed for voting
     * @param tournamentId Tournament identifier
     * @param matchId Match identifier
     * @param pollId Poll identifier
     */
    event PollClosed(bytes32 indexed tournamentId, bytes32 indexed matchId, bytes32 indexed pollId);

    /**
     * @dev Emitted when a user casts votes
     * @param voter The voter address
     * @param tournamentId Tournament identifier
     * @param matchId Match identifier
     * @param pollId Poll identifier
     * @param optionId Chosen option identifier
     * @param votes Number of votes cast
     * @param amountSpent Amount of ATWO spent (votes * pricePerVote)
     */
    event VoteCast(
        address indexed voter,
        bytes32 indexed tournamentId,
        bytes32 indexed matchId,
        bytes32 pollId,
        bytes32 optionId,
        uint256 votes,
        uint256 amountSpent
    );

    /**
     * @dev Emitted when a poll option enablement is updated
     * @param tournamentId Tournament identifier
     * @param matchId Match identifier
     * @param pollId Poll identifier
     * @param optionId Option identifier
     * @param enabled Whether the option is enabled
     */
    event PollOptionUpdated(
        bytes32 indexed tournamentId,
        bytes32 indexed matchId,
        bytes32 indexed pollId,
        bytes32 optionId,
        bool enabled
    );

    /*//////////////////////////////////////////////////////////////
                               INITIALIZE
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Initialize the contract
     * @param _votingToken ERC20 token used to pay for votes
     * @param admin Address granted administrative roles
     * @notice Should be invoked once on the proxy to set initial configuration and roles
     */
    function initialize(address _votingToken, address admin) external;

    /*//////////////////////////////////////////////////////////////
                              EXTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Pause contract operations
     * @notice Only callable by accounts with PAUSER_ROLE
     */
    function pause() external;

    /**
     * @dev Unpause contract operations
     * @notice Only callable by accounts with UNPAUSER_ROLE
     */
    function unpause() external;

    /**
     * @dev Set the global treasury address that receives vote proceeds
     * @param treasury Treasury address
     */
    function setTreasury(address treasury) external;

    /**
     * @dev Open a poll for voting
     * @param tournamentId Tournament identifier
     * @param matchId Match identifier
     * @param pollId Poll identifier
     */
    function openPoll(bytes32 tournamentId, bytes32 matchId, bytes32 pollId) external;

    /**
     * @dev Close a poll for voting
     * @param tournamentId Tournament identifier
     * @param matchId Match identifier
     * @param pollId Poll identifier
     */
    function closePoll(bytes32 tournamentId, bytes32 matchId, bytes32 pollId) external;

    /**
     * @dev Enable or disable a specific option within a poll
     * @param tournamentId Tournament identifier
     * @param matchId Match identifier
     * @param pollId Poll identifier
     * @param optionId Option identifier
     * @param enabled New enablement state
     */
    function setPollOption(
        bytes32 tournamentId,
        bytes32 matchId,
        bytes32 pollId,
        bytes32 optionId,
        bool enabled
    ) external;

    /**
     * @dev Enable or disable multiple options within a poll
     * @param tournamentId Tournament identifier
     * @param matchId Match identifier
     * @param pollId Poll identifier
     * @param optionIds Array of option identifiers
     * @param enabled New enablement state for all provided options
     */
    function setPollOptions(
        bytes32 tournamentId,
        bytes32 matchId,
        bytes32 pollId,
        bytes32[] calldata optionIds,
        bool enabled
    ) external;

    /**
     * @dev Set price per vote for a specific poll
     * @param tournamentId Tournament identifier
     * @param matchId Match identifier
     * @param pollId Poll identifier
     * @param pricePerVote Price per vote (ATWO smallest units)
     */
    function setPricePerVote(bytes32 tournamentId, bytes32 matchId, bytes32 pollId, uint256 pricePerVote) external;

    /**
     * @dev Cast votes for a given poll option
     * @param tournamentId Tournament identifier
     * @param matchId Match identifier
     * @param pollId Poll identifier
     * @param optionId Chosen option identifier
     * @param votes Number of votes to cast (> 0)
     *
     * @notice Transfers `votes * pricePerVote` ATWO from caller to treasury
     * @notice Emits {VoteCast}
     */
    function vote(
        bytes32 tournamentId,
        bytes32 matchId,
        bytes32 pollId,
        bytes32 optionId,
        uint256 votes
    ) external;

    /*//////////////////////////////////////////////////////////////
                                  VIEWS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Returns if a poll is currently open
     * @param tournamentId Tournament identifier
     * @param matchId Match identifier
     * @param pollId Poll identifier
     * @return bool True if the poll is open
     */
    function isPollOpen(bytes32 tournamentId, bytes32 matchId, bytes32 pollId) external view returns (bool);

    /**
     * @dev Returns configured price per vote for a poll (0 if unset)
     * @param tournamentId Tournament identifier
     * @param matchId Match identifier
     * @param pollId Poll identifier
     * @return uint256 Price per vote
     */
    function getPricePerVote(bytes32 tournamentId, bytes32 matchId, bytes32 pollId) external view returns (uint256);

    /**
     * @dev Returns whether a given option is enabled in a poll
     * @param tournamentId Tournament identifier
     * @param matchId Match identifier
     * @param pollId Poll identifier
     * @param optionId Option identifier
     * @return bool True if the option is enabled
     */
    function isOptionEnabled(
        bytes32 tournamentId,
        bytes32 matchId,
        bytes32 pollId,
        bytes32 optionId
    ) external view returns (bool);
}


