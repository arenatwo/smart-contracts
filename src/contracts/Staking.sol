// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {PausableUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import {ReentrancyGuardUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";

import {IStaking} from "../interfaces/IStaking.sol";
import {IMembershipNFT} from "../interfaces/IMembershipNFT.sol";

/**
 * @title Staking
 * @dev Upgradeable staking contract with offchain rewards and lock periods using UUPS pattern
 * @notice This contract allows users to stake tokens and receive offchain rewards
 */
contract Staking is 
    Initializable,
    AccessControlUpgradeable, 
    PausableUpgradeable, 
    ReentrancyGuardUpgradeable,
    UUPSUpgradeable,
    IStaking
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
     * @dev Tournament time window definition.
     * @param startTime Start timestamp (unix seconds) when staking opens for the tournament.
     * @param endTime End timestamp (unix seconds) when staking closes for the tournament.
     *
     * Notes:
     * - A window is considered scheduled when both values are non-zero and startTime < endTime.
     * - Staking is allowed only within [startTime, endTime]. Unstaking is blocked during this interval.
     */
    struct TournamentWindow { uint64 startTime; uint64 endTime; }

    /*//////////////////////////////////////////////////////////////
                            VARIABLES
    //////////////////////////////////////////////////////////////*/
    
    /// @dev The token used for staking (ATWO)
    IERC20 public stakingToken;

    /// @dev Stablecoin used to pay membership (e.g., USDT/USDC/BUSD)
    IERC20 public stableToken;

    /// @dev Global membership price in stable token (same for all franchises/tournaments)
    uint256 public membershipPriceStable;

    /// @dev Per-franchise treasury that receives membership fees
    mapping(bytes32 => address) public franchiseTreasury;

    /// @dev Membership NFT contract per franchise+tournament
    mapping(bytes32 => mapping(bytes32 => address)) public membershipNft;
    
    // User balances per franchise+tournament.
    mapping(address => mapping(bytes32 => mapping(bytes32 => uint256))) public userStakeBalance;

    /// @notice Tournament window storage by tournamentId
    mapping(bytes32 => TournamentWindow) public tournamentWindowById;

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
        __UUPSUpgradeable_init();
        
        stakingToken = IERC20(_stakingToken);
        stableToken = IERC20(_stableToken);
        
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

    function setFranchiseTreasury(bytes32 franchiseId, address treasury) public onlyRole(ADMIN_ROLE) {
        if (treasury == address(0)) revert AddressZero();

        franchiseTreasury[franchiseId] = treasury;

        emit FranchiseTreasuryUpdated(franchiseId, treasury);
    }

    function setMembershipNft(bytes32 franchiseId, bytes32 tournamentId, address nft) public onlyRole(ADMIN_ROLE) {
        if (nft == address(0)) revert AddressZero();

        membershipNft[franchiseId][tournamentId] = nft;

        emit MembershipNftUpdated(franchiseId, tournamentId, nft);
    }

    function setTournamentWindow(bytes32 tournamentId, uint64 startTime, uint64 endTime) public onlyRole(ADMIN_ROLE) {
        if (startTime == 0 || endTime == 0 || startTime >= endTime) 
            revert InvalidTournamentWindow(tournamentId, startTime, endTime);

        tournamentWindowById[tournamentId] = TournamentWindow({ startTime: startTime, endTime: endTime });

        emit TournamentWindowUpdated(tournamentId, startTime, endTime);
    }

    /*//////////////////////////////////////////////////////////////
                           VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function getUserStaked(address user, bytes32 franchiseId, bytes32 tournamentId) public view returns (uint256) {
        return userStakeBalance[user][franchiseId][tournamentId];
    }

    /*//////////////////////////////////////////////////////////////
                          EXTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/
    
    function stake(bytes32 franchiseId, bytes32 tournamentId, uint256 amount) public whenNotPaused nonReentrant {
        address user = msg.sender;

        // Ensure the tournament is scheduled and currently active
        TournamentWindow memory tw = tournamentWindowById[tournamentId];
        if (tw.startTime == 0 || tw.endTime == 0) revert TournamentNotScheduled(tournamentId);
        if (block.timestamp < tw.startTime || block.timestamp > tw.endTime) {
            revert TournamentNotActive(tournamentId, tw.startTime, tw.endTime, uint64(block.timestamp));
        }

        // Require the user to already hold a membership NFT for (franchiseId, tournamentId)
        address memNft = membershipNft[franchiseId][tournamentId];
        if (memNft == address(0)) revert MembershipNftNotSet(franchiseId, tournamentId);

        bool isMember = IMembershipNFT(memNft).hasMembership(user);
        if (!isMember) revert NoMembership(user, franchiseId, tournamentId);

        // Transfer full amount from user to contract and update balance (no fees in MVP)
        if (amount > 0) {
            stakingToken.safeTransferFrom(user, address(this), amount);
            userStakeBalance[user][franchiseId][tournamentId] += amount;
        }

        // Emit staking event with the full amount staked
        emit Staked(user, franchiseId, tournamentId, amount);
    }

    function unstake(bytes32 franchiseId, bytes32 tournamentId, uint256 amount) public whenNotPaused nonReentrant {
        _unstake(franchiseId, tournamentId, amount);
    }

    function unstakeAll(bytes32 franchiseId, bytes32 tournamentId) public whenNotPaused nonReentrant {
        _unstake(franchiseId, tournamentId, 0);
    }

    function purchaseMembership(bytes32 franchiseId, bytes32 tournamentId) public whenNotPaused nonReentrant {
        address user = msg.sender;

        // Ensure membership NFT contract is configured for (franchiseId, tournamentId)
        address memNft = membershipNft[franchiseId][tournamentId];
        if (memNft == address(0)) revert MembershipNftNotSet(franchiseId, tournamentId);

        // Block purchase if the user already owns a membership
        bool isMember = IMembershipNFT(memNft).hasMembership(user);
        if (isMember) revert AlreadyMember(user, franchiseId, tournamentId);

        // Stable token must be configured and global price must be set
        if (address(stableToken) == address(0)) revert StableTokenNotSet();

        uint256 price = membershipPriceStable;
        if (price == 0) revert MembershipPriceNotSet();

        // Treasury must be configured for the franchise
        address treasury = franchiseTreasury[franchiseId];
        if (treasury == address(0)) revert TreasuryNotSet(franchiseId);

        // Collect payment in stable token and forward to the franchise treasury
        stableToken.transferFrom(user, treasury, price);

        // Mint membership NFT via minter role
        IMembershipNFT(memNft).mintMembership(user);
    }

    /*//////////////////////////////////////////////////////////////
                          INTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/
    
    /**
     * @dev Internal function to handle unstaking
     * @param franchiseId Franchise identifier
     * @param tournamentId Tournament identifier
     * @param amount The amount of tokens to unstake (0 for all)
     */
    function _unstake(bytes32 franchiseId, bytes32 tournamentId, uint256 amount) internal {
        address user = msg.sender;

        // Unstaking is only allowed when the tournament is not in progress
        TournamentWindow memory tw = tournamentWindowById[tournamentId];
        if (tw.startTime != 0 && tw.endTime != 0) {
            if (block.timestamp >= tw.startTime && block.timestamp <= tw.endTime) {
                revert TournamentInProgress(tournamentId, tw.startTime, tw.endTime, uint64(block.timestamp));
            }
        }

        // Load user's staked balance for (franchiseId, tournamentId)
        uint256 balance = userStakeBalance[user][franchiseId][tournamentId];
        if (balance == 0) revert NoStake(user, franchiseId, tournamentId);

        // If amount is 0, unstake the full balance; otherwise verify not exceeding balance
        uint256 unstakeAmount = amount == 0 ? balance : amount;
        if (unstakeAmount > balance) revert InsufficientStaked(user, unstakeAmount, balance);

        // Update storage before transferring tokens (checks-effects-interactions)
        userStakeBalance[user][franchiseId][tournamentId] = balance - unstakeAmount;

        // Transfer staking tokens back to the user
        stakingToken.safeTransfer(user, unstakeAmount);

        // Emit unstake event
        emit Unstaked(user, franchiseId, tournamentId, unstakeAmount);
    }

    // ------- Backward-compatible overloads (uint256 -> bytes32) -------
    function setFranchiseTreasury(uint256 franchiseId, address treasury) external onlyRole(ADMIN_ROLE) {
        setFranchiseTreasury(bytes32(franchiseId), treasury);
    }

    function setMembershipNft(uint256 franchiseId, uint256 tournamentId, address nft) external onlyRole(ADMIN_ROLE) {
        setMembershipNft(bytes32(franchiseId), bytes32(tournamentId), nft);
    }

    function setTournamentWindow(uint256 tournamentId, uint64 startTime, uint64 endTime) external onlyRole(ADMIN_ROLE) {
        setTournamentWindow(bytes32(tournamentId), startTime, endTime);
    }

    function getUserStaked(address user, uint256 franchiseId, uint256 tournamentId) external view returns (uint256) {
        return userStakeBalance[user][bytes32(franchiseId)][bytes32(tournamentId)];
    }

    function stake(uint256 franchiseId, uint256 tournamentId, uint256 amount) external {
        stake(bytes32(franchiseId), bytes32(tournamentId), amount);
    }

    function unstake(uint256 franchiseId, uint256 tournamentId, uint256 amount) external {
        unstake(bytes32(franchiseId), bytes32(tournamentId), amount);
    }

    function unstakeAll(uint256 franchiseId, uint256 tournamentId) external {
        unstakeAll(bytes32(franchiseId), bytes32(tournamentId));
    }

    function purchaseMembership(uint256 franchiseId, uint256 tournamentId) external {
        purchaseMembership(bytes32(franchiseId), bytes32(tournamentId));
    }

    /*//////////////////////////////////////////////////////////////
                        UUPS UPGRADE FUNCTIONS
    //////////////////////////////////////////////////////////////*/
    
    /**
     * @dev Authorizes the upgrade of the contract
     * @param newImplementation The address of the new implementation
     * @notice Only callable by accounts with ADMIN_ROLE
     */
    function _authorizeUpgrade(address newImplementation) internal override onlyRole(ADMIN_ROLE) {}
}
