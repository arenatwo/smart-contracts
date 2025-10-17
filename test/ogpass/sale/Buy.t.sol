// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

import {Test} from "forge-std/Test.sol";
import {console} from "forge-std/console.sol";
import {ATWOOGPassSale} from "../../../src/contracts/ATWOOGPassSale.sol";
import {IATWOOGPassSale} from "../../../src/interfaces/IATWOOGPassSale.sol";
import {MockERC20} from "../../mocks/MockERC20.sol";
import {ERC1967Proxy} from "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";
import {ATWOOGPassRarity} from "../../../src/contracts/ATWOOGPassRarity.sol";
import {ATWOOGPassSimple} from "../../../src/contracts/ATWOOGPassSimple.sol";
import {MockVRFWrapper} from "../../mocks/MockVRFWrapper.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";

// Mock contract that rejects ETH transfers to simulate refund failure
contract MockRefundRejector {
    ATWOOGPassSale public sale;
    IERC20 public usdc;
    
    constructor(address payable _sale, address _usdc) {
        sale = ATWOOGPassSale(_sale);
        usdc = IERC20(_usdc);
    }
    
    function buyPass(IATWOOGPassSale.PassType passType, uint256 value) external {
        usdc.approve(address(sale), type(uint256).max);
        sale.buy{value: value}(address(usdc), passType);
    }
    
    // Implement IERC721Receiver to accept NFTs
    function onERC721Received(address, address, uint256, bytes calldata) external pure returns (bytes4) {
        return this.onERC721Received.selector;
    }
    
    receive() external payable {
        revert("Refund failed");
    }
}

contract BuyTest is Test {
    ATWOOGPassSale sale;
    ATWOOGPassRarity rookie;
    ATWOOGPassRarity pro;
    ATWOOGPassSimple champion;
    MockVRFWrapper vrf;
    MockERC20 usdc;

    address admin = address(0xA);
    address buyer = address(0xB);

    function setUp() public {
        // Deploy VRF wrapper first
        vrf = new MockVRFWrapper(address(this), address(0), 0.02 ether);
        
        // Deploy real passes via proxy
        ATWOOGPassSimple championImpl = new ATWOOGPassSimple();
        bytes memory championInit = abi.encodeCall(ATWOOGPassSimple.initialize, ("Champion", "CHMP", 100, address(this)));
        ERC1967Proxy championProxy = new ERC1967Proxy(address(championImpl), championInit);
        champion = ATWOOGPassSimple(address(championProxy));
        
        ATWOOGPassRarity rookieImpl = new ATWOOGPassRarity();
        bytes memory rookieInit = abi.encodeCall(ATWOOGPassRarity.initialize, ("Rookie", "RCK", address(vrf), 100, address(this)));
        ERC1967Proxy rookieProxy = new ERC1967Proxy(address(rookieImpl), rookieInit);
        rookie = ATWOOGPassRarity(address(rookieProxy));
        
        ATWOOGPassRarity proImpl = new ATWOOGPassRarity();
        bytes memory proInit = abi.encodeCall(ATWOOGPassRarity.initialize, ("Pro", "PRO", address(vrf), 100, address(this)));
        ERC1967Proxy proProxy = new ERC1967Proxy(address(proImpl), proInit);
        pro = ATWOOGPassRarity(address(proProxy));
        
        // Configure VRF wrapper to target both rarity passes
        vrf.setConsumer(address(rookie));
        usdc = new MockERC20("MockUSDC", "mUSDC", address(this));

        // Fund buyer native and mint buyer tokens
        vm.deal(buyer, 100 ether);
        usdc.mint(buyer, 1_000_000 ether);

        // Deploy sale via proxy (implementation disables initializers)
        ATWOOGPassSale impl = new ATWOOGPassSale();
        bytes memory init = abi.encodeCall(ATWOOGPassSale.initialize, (address(rookie), address(pro), address(champion), admin));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), init);
        sale = ATWOOGPassSale(payable(address(proxy)));

        // Grant MINTER_ROLEs to sale
        bytes32 MINTER_ROLE = keccak256("MINTER_ROLE");
        rookie.grantRole(MINTER_ROLE, address(sale));
        pro.grantRole(MINTER_ROLE, address(sale));
        champion.grantRole(MINTER_ROLE, address(sale));

        // Configure VRF for rarity passes (needed for estimateVRFCost)
        vm.startPrank(address(this));
        rookie.setVRFWrapper(address(vrf));
        pro.setVRFWrapper(address(vrf));
        vm.stopPrank();

        // Admin config
        vm.prank(admin);
        sale.setTokenAllowed(address(usdc), true);
        vm.startPrank(admin);
        sale.setSupply(IATWOOGPassSale.PassType.Rookie, 10);
        sale.setSupply(IATWOOGPassSale.PassType.Pro, 10);
        sale.setSupply(IATWOOGPassSale.PassType.Champion, 10);
        sale.setStartTime(IATWOOGPassSale.PassType.Rookie, uint64(block.timestamp));
        sale.setStartTime(IATWOOGPassSale.PassType.Pro, uint64(block.timestamp));
        sale.setStartTime(IATWOOGPassSale.PassType.Champion, uint64(block.timestamp));
        sale.setPrice(IATWOOGPassSale.PassType.Rookie, 100 ether);
        sale.setPrice(IATWOOGPassSale.PassType.Pro, 200 ether);
        sale.setPrice(IATWOOGPassSale.PassType.Champion, 300 ether);
        // Set treasury wallet to admin for all tests
        sale.setTreasuryWallet(admin);
        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                                 NEGATIVE
    //////////////////////////////////////////////////////////////*/

    // Buy reverts when token not allowed
    function test_Buy_Reverts_TokenNotAllowed() public {
        // Create a new token that's not allowed
        MockERC20 otherToken = new MockERC20("OtherToken", "OTH", address(this));
        otherToken.mint(buyer, 1_000_000 ether);
        
        vm.startPrank(buyer);
        otherToken.approve(address(sale), type(uint256).max);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassSale.TokenNotAllowed.selector, address(otherToken)));
        sale.buy{value: 0}(address(otherToken), IATWOOGPassSale.PassType.Champion);
        vm.stopPrank();
    }

    // Buy reverts when insufficient VRF fee (Rookie)
    function test_Buy_Reverts_InsufficientVrfFee_Rookie() public {
        vm.startPrank(buyer);
        usdc.approve(address(sale), type(uint256).max);
        
        // Send less than required VRF fee
        uint256 insufficientValue = vrf.reqPrice() - 1;
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassSale.InsufficientVrfFee.selector));
        sale.buy{value: insufficientValue}(address(usdc), IATWOOGPassSale.PassType.Rookie);
        vm.stopPrank();
    }

    // Buy reverts when insufficient VRF fee (Pro)
    function test_Buy_Reverts_InsufficientVrfFee_Pro() public {
        vm.startPrank(buyer);
        usdc.approve(address(sale), type(uint256).max);
        
        // Send less than required VRF fee
        uint256 insufficientValue = vrf.reqPrice() - 1;
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassSale.InsufficientVrfFee.selector));
        sale.buy{value: insufficientValue}(address(usdc), IATWOOGPassSale.PassType.Pro);
        vm.stopPrank();
    }

    // Buy reverts when sale is not open for type (NotOpenForType) - Debug version
    function test_Buy_Reverts_NotOpenForType_Debug() public {
        // Deploy a fresh sale contract
        ATWOOGPassSale impl = new ATWOOGPassSale();
        bytes memory init = abi.encodeCall(ATWOOGPassSale.initialize, (address(rookie), address(pro), address(champion), admin));
        ERC1967Proxy proxy = new ERC1967Proxy(address(impl), init);
        ATWOOGPassSale testSale = ATWOOGPassSale(payable(address(proxy)));
        
        // Grant roles
        bytes32 MINTER_ROLE = keccak256("MINTER_ROLE");
        rookie.grantRole(MINTER_ROLE, address(testSale));
        pro.grantRole(MINTER_ROLE, address(testSale));
        champion.grantRole(MINTER_ROLE, address(testSale));
        
        // Configure VRF for rarity passes (needed for calculateTotalCost)
        vm.startPrank(address(this));
        pro.setVRFWrapper(address(vrf));
        vm.stopPrank();
        
        // Configure basic settings to avoid other revert conditions
        vm.startPrank(admin);
        testSale.setTokenAllowed(address(usdc), true);  // Set token as allowed
        testSale.setPrice(IATWOOGPassSale.PassType.Pro, 200 ether);  // Set price
        testSale.setSupply(IATWOOGPassSale.PassType.Pro, 10);  // Set supply
        // DON'T set Pro start time (so it remains 0) - this should make it not open
        vm.stopPrank();
        
        // Debug: check all the conditions
        uint64 startTime = testSale.startTimeOf(IATWOOGPassSale.PassType.Pro);
        uint256 price = testSale.priceOf(IATWOOGPassSale.PassType.Pro);
        uint256 supply = testSale.remainingSupplyOf(IATWOOGPassSale.PassType.Pro);
        bool tokenAllowed = testSale.allowedToken(address(usdc));
        
        console.log("Start time:", startTime);
        console.log("Price:", price);
        console.log("Supply:", supply);
        console.log("Token allowed:", tokenAllowed);
        console.log("Block timestamp:", block.timestamp);
        console.log("Is open:", startTime != 0 && block.timestamp >= startTime);
        
        // Try to buy Pro - should revert with NotOpenForType
        vm.startPrank(buyer);
        usdc.approve(address(testSale), type(uint256).max);
        
        // Debug: check what calculateTotalCost returns
        uint256 totalCost = testSale.calculateTotalCost(IATWOOGPassSale.PassType.Pro, 0);
        console.log("Total cost:", totalCost);
        
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassSale.NotOpenForType.selector, IATWOOGPassSale.PassType.Pro));
        testSale.buy{value: totalCost}(address(usdc), IATWOOGPassSale.PassType.Pro);
        vm.stopPrank();
    }

    // Buy reverts when sold out (Champion)
    function test_Buy_Reverts_SoldOut_Champion() public {
        // Set supply to 1 and buy it
        vm.prank(admin);
        sale.setSupply(IATWOOGPassSale.PassType.Champion, 1);
        
        // Buy the only available pass
        vm.startPrank(buyer);
        usdc.approve(address(sale), type(uint256).max);
        sale.buy{value: 0}(address(usdc), IATWOOGPassSale.PassType.Champion);
        vm.stopPrank();
        
        // Try to buy another one - should revert with SoldOut
        vm.startPrank(buyer);
        usdc.approve(address(sale), type(uint256).max);
        vm.expectRevert(abi.encodeWithSelector(IATWOOGPassSale.SoldOut.selector, IATWOOGPassSale.PassType.Champion));
        sale.buy{value: 0}(address(usdc), IATWOOGPassSale.PassType.Champion);
        vm.stopPrank();
    }

    // Buy reverts when refund fails (Rookie)
    function test_Buy_Reverts_RefundFails_Rookie() public {
        // Deploy a contract that rejects ETH transfers
        MockRefundRejector rejector = new MockRefundRejector(payable(address(sale)), address(usdc));
        
        // Fund the rejector with USDC and ETH
        usdc.mint(address(rejector), 1_000_000 ether);
        vm.deal(address(rejector), 100 ether);
        
        // Try to buy Rookie pass with the rejector as buyer - should revert with "Refund failed"
        uint256 valueToSend = sale.calculateTotalCost(IATWOOGPassSale.PassType.Rookie, 0);
        vm.expectRevert("Refund failed");
        rejector.buyPass(IATWOOGPassSale.PassType.Rookie, valueToSend);
    }

    // Buy reverts when refund fails (Pro)
    function test_Buy_Reverts_RefundFails_Pro() public {
        // Deploy a contract that rejects ETH transfers
        MockRefundRejector rejector = new MockRefundRejector(payable(address(sale)), address(usdc));
        
        // Fund the rejector with USDC and ETH
        usdc.mint(address(rejector), 1_000_000 ether);
        vm.deal(address(rejector), 100 ether);
        
        // Try to buy Pro pass with the rejector as buyer - should revert with "Refund failed"
        uint256 valueToSend = sale.calculateTotalCost(IATWOOGPassSale.PassType.Pro, 0);
        vm.expectRevert("Refund failed");
        rejector.buyPass(IATWOOGPassSale.PassType.Pro, valueToSend);
    }

    /*//////////////////////////////////////////////////////////////
                                 POSITIVE
    //////////////////////////////////////////////////////////////*/

    // CalculateTotalCost includes margin for Rookie/Pro
    function test_CalculateTotalCost_IncludesMargin() public view {
        // Wrapper price is 0.02 ether; calculateTotalCost adds safety margin 5%
        uint256 rookieMin = vrf.reqPrice();
        uint256 expected = rookieMin + (rookieMin * sale.VRF_SAFETY_BPS()) / 10_000;
        uint256 quoted = sale.calculateTotalCost(IATWOOGPassSale.PassType.Rookie, 0);
        assertEq(quoted, expected);
    }

    // CalculateTotalCost returns zero for Champion
    function test_CalculateTotalCost_ChampionReturnsZero() public view {
        // Champion pass doesn't require VRF fee, so calculateTotalCost should return 0
        uint256 quoted = sale.calculateTotalCost(IATWOOGPassSale.PassType.Champion, 0);
        assertEq(quoted, 0);
    }

    // CalculateTotalCost with custom gas price for Rookie
    function test_CalculateTotalCost_RookieWithCustomGasPrice() public view {
        uint256 gasPrice = 25 gwei;
        uint256 cost = sale.calculateTotalCost(IATWOOGPassSale.PassType.Rookie, gasPrice);
        
        // Should be estimateVRFCostWithGasPrice(1, gasPrice) + safety margin
        uint256 expectedVrfCost = rookie.estimateVRFCostWithGasPrice(1, gasPrice);
        uint256 expectedTotal = expectedVrfCost + (expectedVrfCost * sale.VRF_SAFETY_BPS()) / 10_000;
        
        assertEq(cost, expectedTotal);
    }

    // CalculateTotalCost with custom gas price for Pro
    function test_CalculateTotalCost_ProWithCustomGasPrice() public view {
        uint256 gasPrice = 30 gwei;
        uint256 cost = sale.calculateTotalCost(IATWOOGPassSale.PassType.Pro, gasPrice);
        
        // Should be estimateVRFCostWithGasPrice(1, gasPrice) + safety margin
        uint256 expectedVrfCost = pro.estimateVRFCostWithGasPrice(1, gasPrice);
        uint256 expectedTotal = expectedVrfCost + (expectedVrfCost * sale.VRF_SAFETY_BPS()) / 10_000;
        
        assertEq(cost, expectedTotal);
    }

    // CalculateTotalCost compares zero gas vs custom gas price
    function test_CalculateTotalCost_CompareZeroVsCustomGasPrice() public view {
        uint256 gasPrice = 20 gwei;
        
        uint256 costZeroGas = sale.calculateTotalCost(IATWOOGPassSale.PassType.Rookie, 0);
        uint256 costWithGas = sale.calculateTotalCost(IATWOOGPassSale.PassType.Rookie, gasPrice);
        
        // Cost with gas price should be different from zero gas
        // In our mock, gas price factor = gasPrice / 1e9 = 20, so cost should be higher
        assertTrue(costWithGas > costZeroGas);
        
        // Verify the ratio matches expected gas price factor
        uint256 vrfCostZeroGas = rookie.estimateVRFCost(1);
        uint256 vrfCostWithGas = rookie.estimateVRFCostWithGasPrice(1, gasPrice);
        uint256 expectedRatio = vrfCostWithGas / vrfCostZeroGas;
        uint256 actualRatio = costWithGas / costZeroGas;
        
        assertEq(actualRatio, expectedRatio);
    }

    // CalculateTotalCost with zero gas price should match original behavior
    function test_CalculateTotalCost_ZeroGasPriceMatchesOriginal() public view {
        uint256 costZeroGas = sale.calculateTotalCost(IATWOOGPassSale.PassType.Rookie, 0);
        
        // Should be estimateVRFCost(1) + safety margin (original behavior)
        uint256 expectedVrfCost = rookie.estimateVRFCost(1);
        uint256 expectedTotal = expectedVrfCost + (expectedVrfCost * sale.VRF_SAFETY_BPS()) / 10_000;
        
        assertEq(costZeroGas, expectedTotal);
    }

    // Buy Rookie refunds leftover to buyer
    function test_Buy_Succeeds_RookieRefundsLeftover() public {
        vm.startPrank(buyer);
        usdc.approve(address(sale), type(uint256).max);
        uint256 valueToSend = sale.calculateTotalCost(IATWOOGPassSale.PassType.Rookie, 0);
        uint256 buyerBalBefore = buyer.balance;
        sale.buy{value: valueToSend}(address(usdc), IATWOOGPassSale.PassType.Rookie);
        uint256 buyerBalAfter = buyer.balance;
        // Should have received some refund (leftover from rarity mint)
        assertGt(buyerBalAfter, buyerBalBefore - valueToSend);
        vm.stopPrank();
    }

    // Buy Pro consumes exact value with no refund
    function test_Buy_Succeeds_ProExactConsumesValue() public {
        vm.startPrank(buyer);
        usdc.approve(address(sale), type(uint256).max);
        uint256 valueToSend = sale.calculateTotalCost(IATWOOGPassSale.PassType.Pro, 0);
        uint256 buyerBalBefore = buyer.balance;
        sale.buy{value: valueToSend}(address(usdc), IATWOOGPassSale.PassType.Pro);
        uint256 buyerBalAfter = buyer.balance;
        // No leftover expected (consume == estimate), only gas
        assertApproxEqAbs(buyerBalBefore - buyerBalAfter, valueToSend, 0.001 ether);
        vm.stopPrank();
    }

    // Buy Champion requires no native tokens
    function test_Buy_Succeeds_ChampionRequiresNoNative() public {
        vm.startPrank(buyer);
        usdc.approve(address(sale), type(uint256).max);
        sale.buy(address(usdc), IATWOOGPassSale.PassType.Champion);
        vm.stopPrank();
    }

    /*//////////////////////////////////////////////////////////////
                              TREASURY INTEGRATION
    //////////////////////////////////////////////////////////////*/

    function test_Buy_TransfersFundsToTreasury_WhenSet() public {
        address treasury = address(0x123);
        
        // Set treasury wallet
        vm.prank(admin);
        sale.setTreasuryWallet(treasury);
        
        // Configure sale
        vm.prank(admin);
        sale.setStartTime(IATWOOGPassSale.PassType.Champion, uint64(block.timestamp));
        vm.prank(admin);
        sale.setPrice(IATWOOGPassSale.PassType.Champion, 100 ether);
        
        uint256 treasuryBalanceBefore = usdc.balanceOf(treasury);
        uint256 saleBalanceBefore = usdc.balanceOf(address(sale));
        
        // Buy pass
        vm.startPrank(buyer);
        usdc.approve(address(sale), type(uint256).max);
        
        // No event expected since FundsTransferred was removed
        
        sale.buy(address(usdc), IATWOOGPassSale.PassType.Champion);
        vm.stopPrank();
        
        // Verify funds were transferred to treasury
        assertEq(usdc.balanceOf(treasury), treasuryBalanceBefore + 100 ether);
        assertEq(usdc.balanceOf(address(sale)), saleBalanceBefore); // Sale contract should not hold funds
    }

    function test_Buy_TransfersFundsToDifferentTreasury() public {
        address differentTreasury = address(0x456);
        
        // Set different treasury wallet
        vm.prank(admin);
        sale.setTreasuryWallet(differentTreasury);
        
        // Configure sale
        vm.prank(admin);
        sale.setStartTime(IATWOOGPassSale.PassType.Champion, uint64(block.timestamp));
        vm.prank(admin);
        sale.setPrice(IATWOOGPassSale.PassType.Champion, 100 ether);
        
        uint256 treasuryBalanceBefore = usdc.balanceOf(differentTreasury);
        
        // Buy pass
        vm.startPrank(buyer);
        usdc.approve(address(sale), type(uint256).max);
        
        // No event expected since FundsTransferred was removed
        
        sale.buy(address(usdc), IATWOOGPassSale.PassType.Champion);
        vm.stopPrank();
        
        // Verify funds were transferred to different treasury
        assertEq(usdc.balanceOf(differentTreasury), treasuryBalanceBefore + 100 ether);
    }

    function test_Buy_TransfersFundsToTreasury_RookiePass() public {
        address treasury = address(0x123);
        
        // Set treasury wallet
        vm.prank(admin);
        sale.setTreasuryWallet(treasury);
        
        // Configure sale
        vm.prank(admin);
        sale.setStartTime(IATWOOGPassSale.PassType.Rookie, uint64(block.timestamp));
        vm.prank(admin);
        sale.setPrice(IATWOOGPassSale.PassType.Rookie, 50 ether);
        
        uint256 treasuryBalanceBefore = usdc.balanceOf(treasury);
        
        // Buy pass
        vm.startPrank(buyer);
        usdc.approve(address(sale), type(uint256).max);
        
        // No event expected since FundsTransferred was removed
        
        sale.buy{value: 0.1 ether}(address(usdc), IATWOOGPassSale.PassType.Rookie);
        vm.stopPrank();
        
        // Verify funds were transferred to treasury
        assertEq(usdc.balanceOf(treasury), treasuryBalanceBefore + 50 ether);
    }

    function test_Buy_TransfersFundsToTreasury_ProPass() public {
        address treasury = address(0x123);
        
        // Set treasury wallet
        vm.prank(admin);
        sale.setTreasuryWallet(treasury);
        
        // Configure sale
        vm.prank(admin);
        sale.setStartTime(IATWOOGPassSale.PassType.Pro, uint64(block.timestamp));
        vm.prank(admin);
        sale.setPrice(IATWOOGPassSale.PassType.Pro, 75 ether);
        
        uint256 treasuryBalanceBefore = usdc.balanceOf(treasury);
        
        // Buy pass
        vm.startPrank(buyer);
        usdc.approve(address(sale), type(uint256).max);
        
        // No event expected since FundsTransferred was removed
        
        sale.buy{value: 0.1 ether}(address(usdc), IATWOOGPassSale.PassType.Pro);
        vm.stopPrank();
        
        // Verify funds were transferred to treasury
        assertEq(usdc.balanceOf(treasury), treasuryBalanceBefore + 75 ether);
    }

}

