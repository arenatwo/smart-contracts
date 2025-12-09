// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {PausableUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import {ReentrancyGuardUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";

import {ATWOUpgradeProxyTimelock} from "./ATWOUpgradeProxyTimelock.sol";
import {IATWOVoting} from "../interfaces/IATWOVoting.sol";

/**
 * @title ATWOVoting
 * @dev UUPS-upgradeable voting contract with per-question pricing and role-based administration.
 * @notice Vote actions emit events suitable for off-chain consumption.
 */
contract ATWOVoting is
    Initializable,
    AccessControlUpgradeable,
    PausableUpgradeable,
    ReentrancyGuardUpgradeable,
    ATWOUpgradeProxyTimelock,
    IATWOVoting
{
    using SafeERC20 for IERC20;

    /*//////////////////////////////////////////////////////////////
                                CONSTANTS
    //////////////////////////////////////////////////////////////*/

    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");
    bytes32 public constant UNPAUSER_ROLE = keccak256("UNPAUSER_ROLE");

    /*//////////////////////////////////////////////////////////////
                                 VARIABLES
    //////////////////////////////////////////////////////////////*/

    /// @dev ATWO token used for payments
    IERC20 public votingToken;

    /// @dev Treasury address receiving vote proceeds
    address public treasury;

    /// @dev Question open flag: leagueId => matchId => questionId => open
    mapping(bytes32 => mapping(bytes32 => mapping(bytes32 => bool))) public questionOpen;

    /// @dev Price per vote for question: leagueId => matchId => questionId => price
    mapping(bytes32 => mapping(bytes32 => mapping(bytes32 => uint256))) public pricePerVote;

    /// @dev Option enablement: leagueId => matchId => questionId => optionId => enabled
    mapping(bytes32 => mapping(bytes32 => mapping(bytes32 => mapping(bytes32 => bool)))) public optionEnabled;

    /*//////////////////////////////////////////////////////////////
                                CONSTRUCTOR
    //////////////////////////////////////////////////////////////*/

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /*//////////////////////////////////////////////////////////////
                                 INITIALIZE
    //////////////////////////////////////////////////////////////*/

    function initialize(address _votingToken, address admin) public initializer {
        __AccessControl_init();
        __Pausable_init();
        __ReentrancyGuard_init();
        __ATWOUpgradeProxyTimelock_init(1 days);

        votingToken = IERC20(_votingToken);

        _grantRole(DEFAULT_ADMIN_ROLE, admin);
        _grantRole(ADMIN_ROLE, admin);
        _grantRole(PAUSER_ROLE, admin);
        _grantRole(UNPAUSER_ROLE, admin);
    }

    /*//////////////////////////////////////////////////////////////
                               ADMIN FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function pause() external onlyRole(PAUSER_ROLE) {
        _pause();
    }

    function unpause() external onlyRole(UNPAUSER_ROLE) {
        _unpause();
    }

    function setTreasury(address _treasury) external onlyRole(ADMIN_ROLE) {
        if (_treasury == address(0)) revert AddressZero();

        treasury = _treasury;

        emit TreasuryUpdated(_treasury);
    }

    // bytes32 implementations (declared before wrappers)
    function openQuestion(bytes32 leagueId, bytes32 matchId, bytes32 questionId) external onlyRole(ADMIN_ROLE) {
        questionOpen[leagueId][matchId][questionId] = true;

        emit QuestionOpened(leagueId, matchId, questionId);
    }

    function closeQuestion(bytes32 leagueId, bytes32 matchId, bytes32 questionId) external onlyRole(ADMIN_ROLE) {
        questionOpen[leagueId][matchId][questionId] = false;

        emit QuestionClosed(leagueId, matchId, questionId);
    }

    function setQuestionOption(
        bytes32 leagueId,
        bytes32 matchId,
        bytes32 questionId,
        bytes32 optionId,
        bool enabled
    ) external onlyRole(ADMIN_ROLE) {
        optionEnabled[leagueId][matchId][questionId][optionId] = enabled;

        emit QuestionOptionUpdated(leagueId, matchId, questionId, optionId, enabled);
    }

    function setQuestionOptions(
        bytes32 leagueId,
        bytes32 matchId,
        bytes32 questionId,
        bytes32[] calldata optionIds,
        bool enabled
    ) external onlyRole(ADMIN_ROLE) {
        _setQuestionOptions(leagueId, matchId, questionId, optionIds, enabled);
    }

    function setPricePerVote(
        bytes32 leagueId,
        bytes32 matchId,
        bytes32 questionId,
        uint256 _pricePerVote
    ) external onlyRole(ADMIN_ROLE) {
        pricePerVote[leagueId][matchId][questionId] = _pricePerVote;

        emit PricePerVoteUpdated(leagueId, matchId, questionId, _pricePerVote);
    }

    function setUpgradeTimelockDelay(uint64 delay) external onlyRole(ADMIN_ROLE) {
        _setUpgradeTimelockDelay(delay);
    }

    function vote(
        bytes32 leagueId,
        bytes32 matchId,
        bytes32 questionId,
        bytes32 optionId,
        uint256 votes
    ) external whenNotPaused nonReentrant {
        // Enforce treasury is set
        if (treasury == address(0)) revert TreasuryNotSet();
        
        // Enforce question is open
        if (!questionOpen[leagueId][matchId][questionId]) {
            revert QuestionNotOpen(leagueId, matchId, questionId);
        }

        // Enforce votes is greater than 0
        if (votes == 0) revert InvalidVoteCount(votes);
        uint256 price = pricePerVote[leagueId][matchId][questionId];

        // Enforce price is set
        if (price == 0) revert PricePerVoteNotSet(leagueId, matchId, questionId);

        // Enforce option is enabled
        if (!optionEnabled[leagueId][matchId][questionId][optionId]) {
            revert OptionNotEnabled(leagueId, matchId, questionId, optionId);
        }

        // Compute total amount to transfer
        uint256 total = votes * price;
        // Transfer tokens from caller to treasury
        votingToken.safeTransferFrom(msg.sender, treasury, total);

        emit VoteCast(msg.sender, leagueId, matchId, questionId, optionId, votes, total);
    }

    /*//////////////////////////////////////////////////////////////
                                      VIEWS
    //////////////////////////////////////////////////////////////*/

    function isQuestionOpen(bytes32 leagueId, bytes32 matchId, bytes32 questionId) external view returns (bool) {
        return questionOpen[leagueId][matchId][questionId];
    }

    function getPricePerVote(bytes32 leagueId, bytes32 matchId, bytes32 questionId) external view returns (uint256) {
        return pricePerVote[leagueId][matchId][questionId];
    }

    function isOptionEnabled(
        bytes32 leagueId,
        bytes32 matchId,
        bytes32 questionId,
        bytes32 optionId
    ) external view returns (bool) {
        return optionEnabled[leagueId][matchId][questionId][optionId];
    }

    /*//////////////////////////////////////////////////////////////
                          INTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function _setQuestionOptions(
        bytes32 leagueId,
        bytes32 matchId,
        bytes32 questionId,
        bytes32[] memory optionIds,
        bool enabled
    ) internal {
        uint256 length = optionIds.length;
        for (uint256 i = 0; i < length; i++) {
            bytes32 optionId = optionIds[i];
            optionEnabled[leagueId][matchId][questionId][optionId] = enabled;

            emit QuestionOptionUpdated(leagueId, matchId, questionId, optionId, enabled);
        }
    }

    /*//////////////////////////////////////////////////////////////
                             UUPS UPGRADE FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function _authorizeUpgrade(address newImplementation) internal override onlyRole(ADMIN_ROLE) {
        _checkTimelock(newImplementation);
    }
}


