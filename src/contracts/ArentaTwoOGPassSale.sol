// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";
import {Initializable} from "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import {UUPSUpgradeable} from "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import {AccessControlUpgradeable} from "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";

import {ArentaTwoOGPass} from "./ArentaTwoOGPass.sol";
import {IOGPassSale} from "../interfaces/IOGPassSale.sol";

contract ArentaTwoOGPassSale is Initializable, UUPSUpgradeable, AccessControlUpgradeable, IOGPassSale {
    using SafeERC20 for IERC20;

    bytes32 public constant ADMIN_ROLE = keccak256("ADMIN_ROLE");

    ArentaTwoOGPass public ogPass;

    mapping(address => bool) public allowedToken;
    mapping(address => mapping(PassType => uint256)) public pricePerType; // token => type => price
    mapping(PassType => uint256) public remainingSupply;
    mapping(PassType => bool) public isOpen; // sale open per type

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    function initialize(address ogPassNft, address admin) public initializer {
        if (ogPassNft == address(0) || admin == address(0)) revert AddressZero();

        __AccessControl_init();
        __UUPSUpgradeable_init();

        ogPass = ArentaTwoOGPass(ogPassNft);

        _grantRole(ADMIN_ROLE, admin);
    }

    function _authorizeUpgrade(address newImplementation) internal override onlyRole(ADMIN_ROLE) {}

    // Admin config
    function setTokenAllowed(address token, bool allowed) external onlyRole(ADMIN_ROLE) {
        allowedToken[token] = allowed;
        emit TokenAllowed(token, allowed);
    }

    function setPrice(address token, PassType passType, uint256 price) external onlyRole(ADMIN_ROLE) {
        if (!allowedToken[token]) revert TokenNotAllowed(token);
        pricePerType[token][passType] = price;
        emit PriceSet(token, passType, price);
    }

    function setSupply(PassType passType, uint256 supply) external onlyRole(ADMIN_ROLE) {
        remainingSupply[passType] = supply;
        emit SupplySet(passType, supply);
    }

    function setSaleOpen(PassType passType, bool open) external onlyRole(ADMIN_ROLE) {
        isOpen[passType] = open;
        emit SaleOpenSet(passType, open);
    }

    // Purchase
    function buy(address paymentToken, PassType passType) external {
        if (!isOpen[passType]) revert NotOpenForType(passType);
        if (!allowedToken[paymentToken]) revert TokenNotAllowed(paymentToken);
        uint256 price = pricePerType[paymentToken][passType];
        if (price == 0) revert PriceZero(paymentToken);
        if (remainingSupply[passType] == 0) revert SoldOut(passType);

        // effects
        remainingSupply[passType] -= 1;

        // interactions
        IERC20(paymentToken).safeTransferFrom(msg.sender, address(this), price);
        ogPass.mintTo(msg.sender);

        emit Purchased(msg.sender, passType, paymentToken, price);
    }

    // Views
    function remaining(PassType passType) external view returns (uint256) {
        return remainingSupply[passType];
    }
}
