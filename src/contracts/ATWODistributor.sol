// SPDX-License-Identifier: MIT
pragma solidity 0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import {PausableUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import {ReentrancyGuardUpgradeable} from "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";

import {ATWOUpgradeProxyTimelock} from "./ATWOUpgradeProxyTimelock.sol";
import {IATWODistributor} from "../interfaces/IATWODistributor.sol";
import {IATWOPresale} from "../interfaces/IATWOPresale.sol";

/**
 * @title ATWODistributor
 * @dev Holds ATWO and lets users claim 100% at/after TGE based on Presale contributions.
 */
contract ATWODistributor is 
    Initializable, 
    AccessControlUpgradeable, 
    PausableUpgradeable,
    ReentrancyGuardUpgradeable, 
    ATWOUpgradeProxyTimelock,
    IATWODistributor 
{

    using SafeERC20 for IERC20;

    /*//////////////////////////////////////////////////////////////
                                CONSTANTS
    //////////////////////////////////////////////////////////////*/

    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");
    bytes32 public constant UNPAUSER_ROLE = keccak256("UNPAUSER_ROLE");

    /// @dev Grace period duration (365 days)
    uint64 public constant GRACE_PERIOD_DURATION = 365 days;

    /*//////////////////////////////////////////////////////////////
                                VARIABLES
    //////////////////////////////////////////////////////////////*/

    /// @dev ATWO token used for distribution
    IERC20 public atwo;
    
    /// @dev Presale contract used to read purchased ATWO amounts
    IATWOPresale public presale;

    /// @dev TGE timestamp (unix seconds) after which claims are enabled
    uint64 public tgeTimestamp;

    /// @dev Deployment timestamp (unix seconds) - set during initialization
    uint64 public deploymentTime;

    /// @dev Amount already claimed per user
    mapping(address => uint256) public claimed;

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

    function initialize(address _atwo, address _presale, address admin) public initializer {
        if (_atwo == address(0) || _presale == address(0) || admin == address(0)) revert ZeroAddress();

        __AccessControl_init();
        __Pausable_init();
        __ReentrancyGuard_init();
        __ATWOUpgradeProxyTimelock_init(7 days);

        atwo = IERC20(_atwo);
        presale = IATWOPresale(_presale);
        deploymentTime = uint64(block.timestamp);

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

    function setTgeTimestamp(uint64 ts) external onlyRole(ADMIN_ROLE) {
        tgeTimestamp = ts;

        emit TgeUpdated(ts);
    }

    function seed(uint256 amount) external onlyRole(ADMIN_ROLE) {
        atwo.safeTransferFrom(msg.sender, address(this), amount);

        emit Seed(amount);
    }

    function recover(address to, uint256 amount) external onlyRole(ADMIN_ROLE) {
        if (to == address(0)) revert ZeroAddress();
        
        // Calculate grace period end from actual deployment time
        uint64 gracePeriodEnd = deploymentTime + GRACE_PERIOD_DURATION;
        
        // Ensure sufficient grace period has passed (365 days from deployment)
        if (block.timestamp < gracePeriodEnd) {
            revert GracePeriodNotPassed(uint64(block.timestamp), deploymentTime, gracePeriodEnd);
        }
        
        atwo.safeTransfer(to, amount);

        emit Recover(to, amount);
    }

    function setUpgradeTimelockDelay(uint64 delay) external onlyRole(ADMIN_ROLE) {
        _setUpgradeTimelockDelay(delay);
    }

    /*//////////////////////////////////////////////////////////////
                          EXTERNAL FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function claim() external nonReentrant whenNotPaused {
        if (!(block.timestamp >= tgeTimestamp && tgeTimestamp != 0)) revert NotTGE(uint64(block.timestamp), tgeTimestamp);
        
        uint256 amount = claimable(msg.sender);
        if (amount == 0) revert NothingToClaim();

        claimed[msg.sender] += amount;
        atwo.safeTransfer(msg.sender, amount);

        emit Claimed(msg.sender, amount);
    }

    /*//////////////////////////////////////////////////////////////
                             VIEW FUNCTIONS
    //////////////////////////////////////////////////////////////*/

    function claimable(address user) public view returns (uint256) {
        uint256 total = presale.purchasedAtwo(user);
        uint256 already = claimed[user];

        if (total <= already) return 0;
        
        return total - already;
    }

    /*//////////////////////////////////////////////////////////////
                                 UUPS
    //////////////////////////////////////////////////////////////*/

    function _authorizeUpgrade(address newImplementation) internal override onlyRole(ADMIN_ROLE) {
        _checkTimelock(newImplementation);
    }
}


