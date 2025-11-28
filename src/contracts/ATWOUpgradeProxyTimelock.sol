// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";

/**
 * @title ATWOUpgradeProxyTimelock
 * @dev Base contract for UUPS upgradeable contracts with timelock protection
 * @notice Provides timelock functionality to prevent rapid successive upgrades
 * @notice Inheriting contracts should call _checkTimelock() from their _authorizeUpgrade() function
 */
abstract contract ATWOUpgradeProxyTimelock is Initializable, UUPSUpgradeable {

    /*//////////////////////////////////////////////////////////////
                                VARIABLES
    //////////////////////////////////////////////////////////////*/

    /// @dev Timelock delay for upgrades (default: 7 days)
    uint64 public upgradeTimelockDelay;
    
    /// @dev Timestamp of the last upgrade (0 if never upgraded)
    uint64 public lastUpgradeTime;

    /*//////////////////////////////////////////////////////////////
                                ERRORS
    //////////////////////////////////////////////////////////////*/

    /// @dev Thrown when upgrade is attempted before timelock delay has passed
    /// @param requestedImplementation The requested implementation address
    /// @param earliestUpgradeTime Earliest timestamp when upgrade can be executed
    /// @param currentTime Current block timestamp
    error UpgradeNotAuthorized(address requestedImplementation, uint64 earliestUpgradeTime, uint64 currentTime);

    /*//////////////////////////////////////////////////////////////
                                EVENTS
    //////////////////////////////////////////////////////////////*/

    /// @dev Emitted when upgrade timelock delay is updated
    /// @param newDelay New delay in seconds
    event UpgradeTimelockDelayUpdated(uint64 newDelay);

    /*//////////////////////////////////////////////////////////////
                                INITIALIZER
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Initialize the timelock with default delay
     * @param _upgradeTimelockDelay Initial timelock delay (default: 7 days)
     * @notice Should be called in the initialize function of the inheriting contract
     */
    function __ATWOUpgradeProxyTimelock_init(uint64 _upgradeTimelockDelay) internal onlyInitializing {
        __UUPSUpgradeable_init();

        upgradeTimelockDelay = _upgradeTimelockDelay;
    }

    /*//////////////////////////////////////////////////////////////
                                INTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    /**
     * @dev Internal function to set the timelock delay
     * @param delay Delay in seconds
     */
    function _setUpgradeTimelockDelay(uint64 delay) internal {
        upgradeTimelockDelay = delay;

        emit UpgradeTimelockDelayUpdated(delay);
    }

    /**
     * @dev Check if enough time has passed since last upgrade and update the timestamp
     * @param newImplementation The address of the new implementation
     * @notice Should be called from _authorizeUpgrade() in inheriting contracts
     */
    function _checkTimelock(address newImplementation) internal {
        // Check if enough time has passed since last upgrade
        if (lastUpgradeTime != 0 && block.timestamp < lastUpgradeTime + upgradeTimelockDelay) {
            revert UpgradeNotAuthorized(
                newImplementation,
                lastUpgradeTime + upgradeTimelockDelay,
                uint64(block.timestamp)
            );
        }

        // Update last upgrade time after successful authorization
        lastUpgradeTime = uint64(block.timestamp);
    }
}

