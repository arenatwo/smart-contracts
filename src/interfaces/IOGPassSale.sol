// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

interface IOGPassSale {
    enum PassType { Champion, Pro, Rookie }

    error AddressZero();
    error AmountZero();
    error TokenNotAllowed(address token);
    error PriceZero(address token);
    error SoldOut(PassType passType);
    error NotOpenForType(PassType passType);

    event TokenAllowed(address indexed token, bool allowed);
    event PriceSet(address indexed token, PassType indexed passType, uint256 price);
    event SupplySet(PassType indexed passType, uint256 supply);
    event SaleOpenSet(PassType indexed passType, bool open);
    event Purchased(address indexed buyer, PassType indexed passType, address indexed paymentToken, uint256 price);

    function initialize(address ogPassNft, address admin) external;

    function setTokenAllowed(address token, bool allowed) external;
    function setPrice(address token, PassType passType, uint256 price) external;
    function setSupply(PassType passType, uint256 supply) external;
    function setSaleOpen(PassType passType, bool open) external;

    function buy(address paymentToken, PassType passType) external;

    function remaining(PassType passType) external view returns (uint256);
}
