// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

/**
 * @title IATWOVoting
 * @dev Interface for the ATWOVoting contract.
 */
interface IATWOVoting {

    /*//////////////////////////////////////////////////////////////
                              CUSTOM ERRORS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Thrown when a provided address is the zero address
     */
    error AddressZero();

    /**
     * @dev Thrown when a question is not open for voting
     * @param leagueId League identifier
     * @param matchId Match identifier
     * @param questionId Question identifier
     */
    error QuestionNotOpen(bytes32 leagueId, bytes32 matchId, bytes32 questionId);

    /**
     * @dev Thrown when price per vote is not configured for the question
     * @param leagueId League identifier
     * @param matchId Match identifier
     * @param questionId Question identifier
     */
    error PricePerVoteNotSet(bytes32 leagueId, bytes32 matchId, bytes32 questionId);

    /**
     * @dev Thrown when the number of votes requested is zero
     * @param votes Number of votes requested
     */
    error InvalidVoteCount(uint256 votes);

    /**
     * @dev Thrown when a question option is not enabled
     * @param leagueId League identifier
     * @param matchId Match identifier
     * @param questionId Question identifier
     * @param optionId Option identifier
     */
    error OptionNotEnabled(bytes32 leagueId, bytes32 matchId, bytes32 questionId, bytes32 optionId);

    /**
     * @dev Thrown when treasury is not set
     */
    error TreasuryNotSet();

    /*//////////////////////////////////////////////////////////////
                                  EVENTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Emitted when the treasury address is updated
     * @param treasury New treasury address
     */
    event TreasuryUpdated(address treasury);

    /**
     * @dev Emitted when price per vote is updated for a question
     * @param leagueId League identifier
     * @param matchId Match identifier
     * @param questionId Question identifier
     * @param pricePerVote New price per vote (denominated in ATWO smallest units)
     */
    event PricePerVoteUpdated(bytes32 indexed leagueId, bytes32 indexed matchId, bytes32 indexed questionId, uint256 pricePerVote);

    /**
     * @dev Emitted when a question is opened for voting
     * @param leagueId League identifier
     * @param matchId Match identifier
     * @param questionId Question identifier
     */
    event QuestionOpened(bytes32 indexed leagueId, bytes32 indexed matchId, bytes32 indexed questionId);

    /**
     * @dev Emitted when a question is closed for voting
     * @param leagueId League identifier
     * @param matchId Match identifier
     * @param questionId Question identifier
     */
    event QuestionClosed(bytes32 indexed leagueId, bytes32 indexed matchId, bytes32 indexed questionId);

    /**
     * @dev Emitted when a user casts votes
     * @param voter The voter address
     * @param leagueId League identifier
     * @param matchId Match identifier
     * @param questionId Question identifier
     * @param optionId Chosen option identifier
     * @param votes Number of votes cast
     * @param amountSpent Amount of ATWO spent (votes * pricePerVote)
     */
    event VoteCast(
        address indexed voter,
        bytes32 indexed leagueId,
        bytes32 indexed matchId,
        bytes32 questionId,
        bytes32 optionId,
        uint256 votes,
        uint256 amountSpent
    );

    /**
     * @dev Emitted when a question option enablement is updated
     * @param leagueId League identifier
     * @param matchId Match identifier
     * @param questionId Question identifier
     * @param optionId Option identifier
     * @param enabled Whether the option is enabled
     */
    event QuestionOptionUpdated(
        bytes32 indexed leagueId,
        bytes32 indexed matchId,
        bytes32 indexed questionId,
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
     * @dev Open a question for voting
     * @param leagueId League identifier
     * @param matchId Match identifier
     * @param questionId Question identifier
     */
    function openQuestion(bytes32 leagueId, bytes32 matchId, bytes32 questionId) external;

    /**
     * @dev Close a question for voting
     * @param leagueId League identifier
     * @param matchId Match identifier
     * @param questionId Question identifier
     */
    function closeQuestion(bytes32 leagueId, bytes32 matchId, bytes32 questionId) external;

    /**
     * @dev Enable or disable a specific option within a question
     * @param leagueId League identifier
     * @param matchId Match identifier
     * @param questionId Question identifier
     * @param optionId Option identifier
     * @param enabled New enablement state
     */
    function setQuestionOption(
        bytes32 leagueId,
        bytes32 matchId,
        bytes32 questionId,
        bytes32 optionId,
        bool enabled
    ) external;

    /**
     * @dev Enable or disable multiple options within a question
     * @param leagueId League identifier
     * @param matchId Match identifier
     * @param questionId Question identifier
     * @param optionIds Array of option identifiers
     * @param enabled New enablement state for all provided options
     */
    function setQuestionOptions(
        bytes32 leagueId,
        bytes32 matchId,
        bytes32 questionId,
        bytes32[] calldata optionIds,
        bool enabled
    ) external;

    /**
     * @dev Set price per vote for a specific question
     * @param leagueId League identifier
     * @param matchId Match identifier
     * @param questionId Question identifier
     * @param pricePerVote Price per vote (ATWO smallest units)
     */
    function setPricePerVote(bytes32 leagueId, bytes32 matchId, bytes32 questionId, uint256 pricePerVote) external;

    /**
     * @dev Set the upgrade timelock delay
     * @param delay Delay in seconds
     */
    function setUpgradeTimelockDelay(uint64 delay) external;

    /**
     * @dev Cast votes for a given question option
     * @param leagueId League identifier
     * @param matchId Match identifier
     * @param questionId Question identifier
     * @param optionId Chosen option identifier
     * @param votes Number of votes to cast (> 0)
     *
     * @notice Transfers `votes * pricePerVote` ATWO from caller to treasury
     * @notice Emits {VoteCast}
     */
    function vote(
        bytes32 leagueId,
        bytes32 matchId,
        bytes32 questionId,
        bytes32 optionId,
        uint256 votes
    ) external;

    /*//////////////////////////////////////////////////////////////
                                  VIEWS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Returns if a question is currently open
     * @param leagueId League identifier
     * @param matchId Match identifier
     * @param questionId Question identifier
     * @return bool True if the question is open
     */
    function isQuestionOpen(bytes32 leagueId, bytes32 matchId, bytes32 questionId) external view returns (bool);

    /**
     * @dev Returns configured price per vote for a question (0 if unset)
     * @param leagueId League identifier
     * @param matchId Match identifier
     * @param questionId Question identifier
     * @return uint256 Price per vote
     */
    function getPricePerVote(bytes32 leagueId, bytes32 matchId, bytes32 questionId) external view returns (uint256);

    /**
     * @dev Returns whether a given option is enabled in a question
     * @param leagueId League identifier
     * @param matchId Match identifier
     * @param questionId Question identifier
     * @param optionId Option identifier
     * @return bool True if the option is enabled
     */
    function isOptionEnabled(
        bytes32 leagueId,
        bytes32 matchId,
        bytes32 questionId,
        bytes32 optionId
    ) external view returns (bool);
}


