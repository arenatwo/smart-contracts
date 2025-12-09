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
import {IATWOStaking} from "../interfaces/IATWOStaking.sol";
import {IATWOMemberNFT} from "../interfaces/IATWOMemberNFT.sol";

/**
 * @title ATWOStaking
 * @dev Upgradeable staking contract with offchain rewards and lock periods using UUPS pattern
 * @notice This contract allows users to stake tokens and receive offchain rewards
 */
contract ATWOStaking is 
    Initializable,
    AccessControlUpgradeable, 
    PausableUpgradeable, 
    ReentrancyGuardUpgradeable,
    ATWOUpgradeProxyTimelock,
    IATWOStaking
{
    using SafeERC20 for IERC20;

    /*//////////////////////////////////////////////////////////////
                            CONSTANTS
    //////////////////////////////////////////////////////////////*/

    /// @dev Role identifier for admin accounts
    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    
    /// @dev Role identifier for accounts that can pause the contract
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");

    /// @dev Role identifier for accounts that can unpause the contract
    bytes32 public constant UNPAUSER_ROLE = keccak256("UNPAUSER_ROLE");

    /*//////////////////////////////////////////////////////////////
                              STRUCTS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev League time window definition.
     * @param startTime Start timestamp (unix seconds) when staking opens for the league.
     * @param endTime End timestamp (unix seconds) when staking closes for the league.
     *
     * Notes:
     * - A window is considered scheduled when both values are non-zero and startTime < endTime.
     * - Staking is allowed only within [startTime, endTime) (inclusive start, exclusive end).
     * - Unstaking is blocked during [startTime, endTime) interval.
     */
    struct LeagueWindow {
        uint64 startTime; 
        uint64 endTime; 
    }
    
    /**
     * @dev Aggregate stats for a team within a league
     * - stakerCount: number of unique addresses with non-zero stake for (leagueId, teamId)
     * - totalStaked: total ATWO staked into (leagueId, teamId)
     */
    struct TeamStats { 
        uint256 stakerCount; 
        uint256 totalStaked; 
    }

    /*//////////////////////////////////////////////////////////////
                            VARIABLES
    //////////////////////////////////////////////////////////////*/
    
    /// @dev The token used for staking (ATWO)
    IERC20 public stakingToken;

    /// @dev Stablecoin used to pay membership (e.g., USDT/USDC/BUSD)
    IERC20 public stableToken;

    /// @dev Global membership price in stable token (same for all leagues/tournaments)
    uint256 public membershipPriceStable;

    /// @dev Per-team treasury that receives membership fees
    mapping(bytes32 => address) public teamTreasury;

    /// @dev Member NFT contract per league and team
    mapping(bytes32 => mapping(bytes32 => address)) public memberNft;
    
    ///@dev User balances per league and team
    mapping(address => mapping(bytes32 => mapping(bytes32 => uint256))) public userStakeBalance;

    ///@dev Team stats per league and team
    mapping(bytes32 => mapping(bytes32 => TeamStats)) private teamStats;

    /// @dev League window storage per league
    mapping(bytes32 => LeagueWindow) public leagueWindowById;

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
    
    function initialize(
        address _stakingToken,
        address _stableToken,
        address admin
    ) public initializer {
        __AccessControl_init();
        __Pausable_init();
        __ReentrancyGuard_init();
        __ATWOUpgradeProxyTimelock_init(1 days);
        
        stakingToken = IERC20(_stakingToken);
        stableToken = IERC20(_stableToken);
        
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

    function setStableToken(address token) external onlyRole(ADMIN_ROLE) {
        if (token == address(0)) revert AddressZero();
        
        stableToken = IERC20(token);

        emit StableTokenUpdated(token);
    }

    function setMembershipPriceStable(uint256 priceStable) external onlyRole(ADMIN_ROLE) {
        membershipPriceStable = priceStable;

        emit MembershipPriceStableUpdated(priceStable);
    }

    function setTeamTreasury(bytes32 teamId, address treasury) external onlyRole(ADMIN_ROLE) {
        if (treasury == address(0)) revert AddressZero();

        teamTreasury[teamId] = treasury;

        emit TeamTreasuryUpdated(teamId, treasury);
    }

    function setMemberNft(bytes32 leagueId, bytes32 teamId, address nft) external onlyRole(ADMIN_ROLE) {
        if (nft == address(0)) revert AddressZero();

        memberNft[leagueId][teamId] = nft;

        emit MemberNftUpdated(leagueId, teamId, nft);
    }

    function setLeagueWindow(bytes32 leagueId, uint64 startTime, uint64 endTime) external onlyRole(ADMIN_ROLE) {
        if (startTime == 0 || endTime == 0 || startTime >= endTime) 
            revert InvalidLeagueWindow(leagueId, startTime, endTime);

        leagueWindowById[leagueId] = LeagueWindow({ startTime: startTime, endTime: endTime });

        emit LeagueWindowUpdated(leagueId, startTime, endTime);
    }

    function setUpgradeTimelockDelay(uint64 delay) external onlyRole(ADMIN_ROLE) {
        _setUpgradeTimelockDelay(delay);
    }

    /*//////////////////////////////////////////////////////////////
                          EXTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/
    
    function purchaseMembership(bytes32 leagueId, bytes32 teamId) external whenNotPaused nonReentrant {
        address user = msg.sender;

        // Ensure membership NFT contract is configured for league/team
        address memNft = memberNft[leagueId][teamId];
        if (memNft == address(0)) revert MemberNftNotSet(leagueId, teamId);

        // Block purchase if the user already owns a membership
        bool isMember = IATWOMemberNFT(memNft).hasMembership(user);
        if (isMember) revert AlreadyMember(user, leagueId, teamId);

        // Stable token must be configured and global price must be set
        if (address(stableToken) == address(0)) revert StableTokenNotSet();

        uint256 price = membershipPriceStable;
        if (price == 0) revert MembershipPriceNotSet();

        // Treasury must be configured for the team
        address treasury = teamTreasury[teamId];
        if (treasury == address(0)) revert TreasuryNotSet(teamId);

        // Collect payment in stable token and forward to the team treasury
        stableToken.safeTransferFrom(user, treasury, price);

        // Mint membership NFT via minter role
        IATWOMemberNFT(memNft).mintMembership(user);

        emit MemberNftPurchased(user, leagueId, teamId, price);
    }

    function stake(bytes32 leagueId, bytes32 teamId, uint256 amount) external whenNotPaused nonReentrant {
        address user = msg.sender;

        // Ensure the amount is greater than 0
        if (amount == 0) revert InvalidAmount(amount);

        // Ensure the league is scheduled and currently active
        LeagueWindow memory leagueWindow = leagueWindowById[leagueId];
        if (leagueWindow.startTime == 0 || leagueWindow.endTime == 0) revert LeagueNotScheduled(leagueId);
        if (block.timestamp < leagueWindow.startTime || block.timestamp >= leagueWindow.endTime) {
            revert LeagueNotActive(leagueId, leagueWindow.startTime, leagueWindow.endTime, uint64(block.timestamp));
        }

        // Require the user to already hold a membership NFT for league/team
        address memNft = memberNft[leagueId][teamId];
        if (memNft == address(0)) revert MemberNftNotSet(leagueId, teamId);

        bool isMember = IATWOMemberNFT(memNft).hasMembership(user);
        if (!isMember) revert NoMembership(user, leagueId, teamId);

        // Transfer tokens from user to contract
        stakingToken.safeTransferFrom(user, address(this), amount);
        // If user's first stake in this team for this league, increment stakerCount
        if (userStakeBalance[user][leagueId][teamId] == 0) {
            teamStats[leagueId][teamId].stakerCount += 1;
        }

        // Update balances
        userStakeBalance[user][leagueId][teamId] += amount;
        teamStats[leagueId][teamId].totalStaked += amount;

        // Emit staking event with the amount staked
        emit Staked(user, leagueId, amount);
    }

    function unstake(bytes32 leagueId, bytes32 teamId, uint256 amount) external whenNotPaused nonReentrant {
        _unstakeTeam(leagueId, teamId, amount);
    }

    function unstakeAll(bytes32 leagueId, bytes32 teamId) external whenNotPaused nonReentrant {
        _unstakeTeam(leagueId, teamId, 0);
    }

    /*//////////////////////////////////////////////////////////////
                                   VIEWS
    //////////////////////////////////////////////////////////////*/

    function getTeamStats(bytes32 leagueId, bytes32 teamId) external view returns (uint256 stakerCount, uint256 totalStaked) {
        TeamStats memory stats = teamStats[leagueId][teamId];
        return (stats.stakerCount, stats.totalStaked);
    }

    /*//////////////////////////////////////////////////////////////
                          INTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function _unstakeTeam(bytes32 leagueId, bytes32 teamId, uint256 amount) internal {
        address user = msg.sender;

        // Unstaking is only allowed when the league is not in progress
        LeagueWindow memory leagueWindow = leagueWindowById[leagueId];
        if (leagueWindow.startTime != 0 && leagueWindow.endTime != 0) {
            if (block.timestamp >= leagueWindow.startTime && block.timestamp < leagueWindow.endTime) {
                revert LeagueInProgress(leagueId, leagueWindow.startTime, leagueWindow.endTime, uint64(block.timestamp));
            }
        }

        // Ensure the user has staked in this team for this league
        uint256 balance = userStakeBalance[user][leagueId][teamId];
        if (balance == 0) revert NoStake(user, leagueId);

        // Determine the amount to unstake
        uint256 unstakeAmount = amount == 0 ? balance : amount;
        // Ensure the user has enough staked to unstake
        if (unstakeAmount > balance) revert InsufficientStaked(user, unstakeAmount, balance);

        // Update balances
        userStakeBalance[user][leagueId][teamId] = balance - unstakeAmount;
        teamStats[leagueId][teamId].totalStaked -= unstakeAmount;

        // If user's last stake in this team for this league, decrement stakerCount
        if (userStakeBalance[user][leagueId][teamId] == 0) {
            teamStats[leagueId][teamId].stakerCount -= 1;
        }

        // Transfer tokens from contract to user
        stakingToken.safeTransfer(user, unstakeAmount);
        
        emit Unstaked(user, leagueId, unstakeAmount);
    }

    /*//////////////////////////////////////////////////////////////
                        UUPS UPGRADE FUNCTIONS
    //////////////////////////////////////////////////////////////*/
    
    /**
     * @dev Authorizes the upgrade of the contract
     * @param newImplementation The address of the new implementation
     * @notice Only callable by accounts with ADMIN_ROLE
     */
    function _authorizeUpgrade(address newImplementation) internal override onlyRole(ADMIN_ROLE) {
        _checkTimelock(newImplementation);
    }
}
