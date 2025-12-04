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
import {IATWOVesting} from "../interfaces/IATWOVesting.sol";

/**
 * @title ATWOVesting
 * @dev Linear vesting with cliff per-beneficiary. Upgradeable via UUPS.
 */
contract ATWOVesting is 
    Initializable,
    AccessControlUpgradeable,
    PausableUpgradeable,
    ReentrancyGuardUpgradeable,
    ATWOUpgradeProxyTimelock,
    IATWOVesting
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

    /// @dev Token being vested
    IERC20 public vestedToken;

    /// @dev Per-user vesting schedules
    mapping(address => VestingSchedule) public scheduleByUser;

    /// @dev Total vesting obligations across all schedules (sum of all schedule.total)
    uint256 public totalVestingObligations;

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

    function initialize(address token, address admin) public initializer {
        if (token == address(0) || admin == address(0)) revert ZeroAddress();

        __AccessControl_init();
        __Pausable_init();
        __ReentrancyGuard_init();
        __ATWOUpgradeProxyTimelock_init(1 days);

        vestedToken = IERC20(token);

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

    function setSchedule(
        address user,
        uint64 startTime,
        uint64 cliffDuration,
        uint64 vestingDuration,
        uint256 total
    ) external onlyRole(ADMIN_ROLE) {
        if (user == address(0)) revert ZeroAddress();
        // Requirements: startTime > 0, vestingDuration > 0; cliffDuration can be 0
        if (!(startTime > 0 && vestingDuration > 0)) revert InvalidSchedule(startTime, cliffDuration, vestingDuration);

        VestingSchedule storage schedule = scheduleByUser[user];

        // Preserve claimed value if schedule already exists
        uint256 alreadyClaimed = schedule.claimed;
        // New total must be >= already claimed
        if (total < alreadyClaimed) {
            // Treat as invalid schedule if trying to shrink below claimed
            revert InvalidSchedule(startTime, cliffDuration, vestingDuration);
        }

        // Calculate currently vested (accrued) amount based on existing schedule
        uint256 currentlyVested = 0;
        if (schedule.total > 0) {
            currentlyVested = getUnlockedAmount(user, uint64(block.timestamp));
        }

        // Ensure new total cannot fall below already vested amount
        // This protects user entitlements even if they haven't claimed yet
        if (total < currentlyVested) {
            revert InvalidSchedule(startTime, cliffDuration, vestingDuration);
        }

        // Calculate new total obligations: only count unclaimed portions
        // oldTotal represents the unclaimed part of the previous schedule
        uint256 oldTotal = schedule.total - alreadyClaimed;
        // newTotalObligations adjusts by removing old unclaimed and adding new unclaimed
        uint256 newTotalObligations = totalVestingObligations - oldTotal + (total - alreadyClaimed);

        // Ensure contract balance can cover all vesting obligations
        uint256 contractBalance = vestedToken.balanceOf(address(this));
        if (contractBalance < newTotalObligations) {
            revert InsufficientBalance(newTotalObligations, contractBalance);
        }

        // Update total obligations
        totalVestingObligations = newTotalObligations;

        schedule.startTime = startTime;
        schedule.cliffDuration = cliffDuration;
        schedule.vestingDuration = vestingDuration;
        schedule.total = total;
        schedule.claimed = alreadyClaimed;

        emit ScheduleUpdated(user, startTime, cliffDuration, vestingDuration, total);
    }

    function setScheduleBatch(
        address[] calldata users,
        uint64[] calldata startTimes,
        uint64[] calldata cliffDurations,
        uint64[] calldata vestingDurations,
        uint256[] calldata totals
    ) external onlyRole(ADMIN_ROLE) {
        uint256 length = users.length;
        if (!(length == startTimes.length && length == cliffDurations.length && length == vestingDurations.length && length == totals.length)) {
            revert LengthMismatch();
        }

        // Calculate total new obligations for all users in batch
        uint256 newTotalObligations = totalVestingObligations;
        for (uint256 i = 0; i < length; i++) {
            address user = users[i];
            if (user == address(0)) revert ZeroAddress();

            uint64 startTime = startTimes[i];
            uint64 cliffDuration = cliffDurations[i];
            uint64 vestingDuration = vestingDurations[i];
            uint256 total = totals[i];

            if (!(startTime > 0 && vestingDuration > 0)) {
                revert InvalidSchedule(startTime, cliffDuration, vestingDuration);
            }

            VestingSchedule storage schedule = scheduleByUser[user];

            uint256 alreadyClaimed = schedule.claimed;
            if (total < alreadyClaimed) {
                revert InvalidSchedule(startTime, cliffDuration, vestingDuration);
            }

            // Calculate currently vested (accrued) amount based on existing schedule
            uint256 currentlyVested = 0;
            if (schedule.total > 0) {
                currentlyVested = getUnlockedAmount(user, uint64(block.timestamp));
            }

            // Ensure new total cannot fall below already vested amount
            // This protects user entitlements even if they haven't claimed yet
            if (total < currentlyVested) {
                revert InvalidSchedule(startTime, cliffDuration, vestingDuration);
            }

            // Update total obligations: only count unclaimed portions
            // oldTotal represents the unclaimed part of the previous schedule
            uint256 oldTotal = schedule.total - alreadyClaimed;
            // Adjust obligations: remove old unclaimed and add new unclaimed
            newTotalObligations = newTotalObligations - oldTotal + (total - alreadyClaimed);
        }

        // Ensure contract balance can cover all vesting obligations after batch update
        uint256 contractBalance = vestedToken.balanceOf(address(this));
        if (contractBalance < newTotalObligations) {
            revert InsufficientBalance(newTotalObligations, contractBalance);
        }

        // Update schedules and total obligations
        totalVestingObligations = newTotalObligations;
        for (uint256 i = 0; i < length; i++) {
            address user = users[i];
            uint64 startTime = startTimes[i];
            uint64 cliffDuration = cliffDurations[i];
            uint64 vestingDuration = vestingDurations[i];
            uint256 total = totals[i];

            VestingSchedule storage schedule = scheduleByUser[user];
            uint256 alreadyClaimed = schedule.claimed;

            schedule.startTime = startTime;
            schedule.cliffDuration = cliffDuration;
            schedule.vestingDuration = vestingDuration;
            schedule.total = total;
            schedule.claimed = alreadyClaimed;

            emit ScheduleUpdated(user, startTime, cliffDuration, vestingDuration, total);
        }
    }

    function setUpgradeTimelockDelay(uint64 delay) external onlyRole(ADMIN_ROLE) {
        _setUpgradeTimelockDelay(delay);
    } 

    /*//////////////////////////////////////////////////////////////
                            EXTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function claim() external nonReentrant whenNotPaused {
        uint256 amount = getClaimableAmount(msg.sender);
        if (amount == 0) revert NothingToClaim();

        scheduleByUser[msg.sender].claimed += amount;
        
        // Decrease total obligations by the claimed amount
        totalVestingObligations -= amount;
        
        vestedToken.safeTransfer(msg.sender, amount);

        emit Claimed(msg.sender, amount);
    }

    /*//////////////////////////////////////////////////////////////
                               VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function getClaimableAmount(address user) public view returns (uint256 claimableAmount) {
        VestingSchedule memory schedule = scheduleByUser[user];
        if (schedule.total == 0) return 0;

        uint256 unlockedAmount = getUnlockedAmount(user, uint64(block.timestamp));
        if (unlockedAmount <= schedule.claimed) return 0;
        return unlockedAmount - schedule.claimed;
    }

    function getUnlockedAmount(address user, uint64 timestamp) public view returns (uint256 unlockedAmount) {
        VestingSchedule memory schedule = scheduleByUser[user];
        if (schedule.total == 0) return 0;

        uint256 cliffEnd = uint256(schedule.startTime) + uint256(schedule.cliffDuration);
        uint256 vestingEnd = cliffEnd + uint256(schedule.vestingDuration);

        // Before end of cliff => 0
        if (timestamp < cliffEnd) return 0;

        // After vesting completes => total
        if (timestamp >= vestingEnd) return schedule.total;

        // Linear vesting from cliffEnd to vestingEnd
        uint256 elapsed = uint256(timestamp) - cliffEnd;
        return (schedule.total * elapsed) / uint256(schedule.vestingDuration);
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



