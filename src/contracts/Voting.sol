// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {PausableUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import {ReentrancyGuardUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";

import {IVoting} from "../interfaces/IVoting.sol";

/**
 * @title Voting
 * @dev UUPS-upgradeable voting contract with per-poll pricing and role-based administration.
 * @notice Vote actions emit events suitable for off-chain consumption.
 */
contract Voting is
    Initializable,
    AccessControlUpgradeable,
    PausableUpgradeable,
    ReentrancyGuardUpgradeable,
    UUPSUpgradeable,
    IVoting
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

    /// @dev Poll open flag: tournamentId => matchId => pollId => open
    mapping(uint256 => mapping(uint256 => mapping(uint256 => bool))) public pollOpen;

    /// @dev Price per vote for poll: tournamentId => matchId => pollId => price
    mapping(uint256 => mapping(uint256 => mapping(uint256 => uint256))) public pricePerVote;

    /// @dev Option enablement: tournamentId => matchId => pollId => optionId => enabled
    mapping(uint256 => mapping(uint256 => mapping(uint256 => mapping(uint256 => bool)))) public optionEnabled;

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
        __UUPSUpgradeable_init();

        votingToken = IERC20(_votingToken);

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

    function openPoll(uint256 tournamentId, uint256 matchId, uint256 pollId) external onlyRole(ADMIN_ROLE) {
        pollOpen[tournamentId][matchId][pollId] = true;

        emit PollOpened(tournamentId, matchId, pollId);
    }

    function closePoll(uint256 tournamentId, uint256 matchId, uint256 pollId) external onlyRole(ADMIN_ROLE) {
        pollOpen[tournamentId][matchId][pollId] = false;
        
        emit PollClosed(tournamentId, matchId, pollId);
    }

    function setPollOption(
        uint256 tournamentId,
        uint256 matchId,
        uint256 pollId,
        uint256 optionId,
        bool enabled
    ) external onlyRole(ADMIN_ROLE) {
        optionEnabled[tournamentId][matchId][pollId][optionId] = enabled;

        emit PollOptionUpdated(tournamentId, matchId, pollId, optionId, enabled);
    }

    function setPollOptions(
        uint256 tournamentId,
        uint256 matchId,
        uint256 pollId,
        uint256[] calldata optionIds,
        bool enabled
    ) external onlyRole(ADMIN_ROLE) {
        uint256 length = optionIds.length;
        for (uint256 i = 0; i < length; i++) {
            uint256 optionId = optionIds[i];
            optionEnabled[tournamentId][matchId][pollId][optionId] = enabled;

            emit PollOptionUpdated(tournamentId, matchId, pollId, optionId, enabled);
        }
    }

    function setPricePerVote(
        uint256 tournamentId,
        uint256 matchId,
        uint256 pollId,
        uint256 _pricePerVote
    ) external onlyRole(ADMIN_ROLE) {
        pricePerVote[tournamentId][matchId][pollId] = _pricePerVote;

        emit PricePerVoteUpdated(tournamentId, matchId, pollId, _pricePerVote);
    }

    /*//////////////////////////////////////////////////////////////
                               EXTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function vote(
        uint256 tournamentId,
        uint256 matchId,
        uint256 pollId,
        uint256 optionId,
        uint256 votes
    ) external whenNotPaused nonReentrant {
        // Ensure poll is open
        if (!pollOpen[tournamentId][matchId][pollId]) {
            revert PollNotOpen(tournamentId, matchId, pollId);
        }

        // Validate votes > 0
        if (votes == 0) revert InvalidVoteCount(votes);

        // Price must be configured
        uint256 p = pricePerVote[tournamentId][matchId][pollId];
        if (p == 0) revert PricePerVoteNotSet(tournamentId, matchId, pollId);

        // Option must be enabled
        if (!optionEnabled[tournamentId][matchId][pollId][optionId]) {
            revert OptionNotEnabled(tournamentId, matchId, pollId, optionId);
        }

        // Compute total and transfer to treasury
        uint256 total = votes * p;
        votingToken.safeTransferFrom(msg.sender, treasury, total);

        emit VoteCast(msg.sender, tournamentId, matchId, pollId, optionId, votes, total);
    }

    /*//////////////////////////////////////////////////////////////
                                      VIEWS
    //////////////////////////////////////////////////////////////*/

    function isPollOpen(uint256 tournamentId, uint256 matchId, uint256 pollId) external view returns (bool) {
        return pollOpen[tournamentId][matchId][pollId];
    }

    function getPricePerVote(uint256 tournamentId, uint256 matchId, uint256 pollId) external view returns (uint256) {
        return pricePerVote[tournamentId][matchId][pollId];
    }

    function isOptionEnabled(
        uint256 tournamentId,
        uint256 matchId,
        uint256 pollId,
        uint256 optionId
    ) external view returns (bool) {
        return optionEnabled[tournamentId][matchId][pollId][optionId];
    }

    /*//////////////////////////////////////////////////////////////
                             UUPS UPGRADE FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function _authorizeUpgrade(address newImplementation) internal override onlyRole(ADMIN_ROLE) {}
}


