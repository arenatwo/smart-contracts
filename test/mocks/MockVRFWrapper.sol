// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

/**
 * @title MockVRFWrapper
 * @dev Mock implementation of VRF V2 Plus Wrapper for testing
 */
contract MockVRFWrapper {
    
    /// @dev Mock request counter
    uint256 private _requestCounter;
    
    /// @dev Mock cost per request (in wei)
    uint256 public MOCK_COST_PER_REQUEST = 0.001 ether; // 0.001 ETH
    
    /// @dev Mock gas limit
    uint32 public constant MOCK_GAS_LIMIT = 200000;
    
    /// @dev Mock confirmations
    uint16 public constant MOCK_CONFIRMATIONS = 3;
    
    /// @dev Events
    event MockRandomWordsRequested(uint256 indexed requestId, uint32 numWords, uint32 gasLimit, uint16 confirmations);
    event MockRandomWordsFulfilled(uint256 indexed requestId, uint256[] randomWords);
    
    /// @dev Mock request data
    struct MockRequest {
        uint32 numWords;
        uint32 gasLimit;
        uint16 confirmations;
        address requester;
        bool fulfilled;
        bool forceFulfill;
        uint256[] forcedRandomWords;
    }
    
    mapping(uint256 => MockRequest) public mockRequests;
    
    /// @dev Admin address for forcing rarities
    address public admin;
    
    /// @dev Modifier for admin functions
    modifier onlyAdmin() {
        require(msg.sender == admin, "Only admin");
        _;
    }
    
    /// @dev Constructor for compatibility with existing tests
    constructor(address _admin, address, uint256) {
        admin = _admin;
    }
    
    /// @dev Mock random words for testing
    uint256[] private _mockRandomWords = [
        1234567890123456789012345678901234567890123456789012345678901234,
        9876543210987654321098765432109876543210987654321098765432109876,
        5555555555555555555555555555555555555555555555555555555555555555,
        1111111111111111111111111111111111111111111111111111111111111111,
        9999999999999999999999999999999999999999999999999999999999999999
    ];
    
    /// @dev Next random word to use (for forcing specific rarities)
    uint256 private _nextRandomWord;
    
    /// @dev Rarity values for forcing specific rarities
    /// 0-9 = LEGENDARY (10%)
    /// 10-29 = RARE (20%) 
    /// 30-99 = COMMON (70%)
    uint256 public constant LEGENDARY_MAX = 9;
    uint256 public constant RARE_MAX = 29;
    
    function calculateRequestPriceNative(uint32 /* gasLimit */, uint32 numWords) external view returns (uint256) {
        // Simple calculation: base cost * numWords
        return MOCK_COST_PER_REQUEST * numWords;
    }

    function estimateRequestPriceNative(uint32 /* gasLimit */, uint32 numWords, uint256 gasPrice) external view returns (uint256) {
        // Simple calculation: base cost * numWords * gas price factor
        // For testing purposes, we'll use a simple multiplier based on gas price
        uint256 gasPriceFactor = gasPrice > 0 ? gasPrice / 1e9 : 1; // Convert wei to gwei for factor
        return MOCK_COST_PER_REQUEST * numWords * gasPriceFactor;
    }
    
    function requestRandomWordsInNative(
        uint32 gasLimit,
        uint16 confirmations,
        uint32 numWords,
        bytes calldata /* extraArgs */
    ) external payable returns (uint256 requestId) {
        // Increment request counter
        _requestCounter++;
        requestId = _requestCounter;
        
        // Store mock request
        mockRequests[requestId] = MockRequest({
            numWords: numWords,
            gasLimit: gasLimit,
            confirmations: confirmations,
            requester: msg.sender,
            fulfilled: false,
            forceFulfill: false,
            forcedRandomWords: new uint256[](0)
        });
        
        emit MockRandomWordsRequested(requestId, numWords, gasLimit, confirmations);
        
        // Don't auto-fulfill, wait for manual fulfillment
        
        return requestId;
    }
    
    function _fulfillRequest(uint256 requestId) internal {
        MockRequest storage request = mockRequests[requestId];
        require(!request.fulfilled, "Request already fulfilled");
        
        uint256[] memory randomWords;
        
        if (request.forceFulfill && request.forcedRandomWords.length > 0) {
            // Use forced random words
            randomWords = request.forcedRandomWords;
        } else {
            // Generate mock random words
            randomWords = new uint256[](request.numWords);
            for (uint32 i = 0; i < request.numWords; i++) {
                randomWords[i] = _mockRandomWords[i % _mockRandomWords.length] + requestId + i;
            }
        }
        
        // Mark as fulfilled
        request.fulfilled = true;
        
        emit MockRandomWordsFulfilled(requestId, randomWords);
        
        // Call the callback function on the requester
        (bool success, ) = request.requester.call(
            abi.encodeWithSignature("rawFulfillRandomWords(uint256,uint256[])", requestId, randomWords)
        );
        
        require(success, "Callback failed");
    }
    
    /// @dev Force fulfill a request with specific random words
    function forceFulfillRequest(uint256 requestId, uint256[] calldata randomWords) external onlyAdmin {
        MockRequest storage request = mockRequests[requestId];
        require(!request.fulfilled, "Request already fulfilled");
        require(randomWords.length == request.numWords, "Invalid random words length");
        
        request.forceFulfill = true;
        request.forcedRandomWords = randomWords;
        
        _fulfillRequest(requestId);
    }
    
    /// @dev Force fulfill with specific rarity
    function forceFulfillWithRarity(uint256 requestId, uint8 rarity) external onlyAdmin {
        MockRequest storage request = mockRequests[requestId];
        require(!request.fulfilled, "Request already fulfilled");
        require(rarity >= 1 && rarity <= 3, "Invalid rarity"); // 1=COMMON, 2=RARE, 3=LEGENDARY (NONE=0 not allowed)
        
        uint256[] memory randomWords = new uint256[](request.numWords);
        
        for (uint32 i = 0; i < request.numWords; i++) {
            if (rarity == 3) { // LEGENDARY
                randomWords[i] = LEGENDARY_MAX; // 9
            } else if (rarity == 2) { // RARE
                randomWords[i] = LEGENDARY_MAX + 1; // 10
            } else { // COMMON (rarity == 1)
                randomWords[i] = RARE_MAX + 1; // 30
            }
        }
        
        request.forceFulfill = true;
        request.forcedRandomWords = randomWords;
        
        _fulfillRequest(requestId);
    }
    
    /// @dev Auto fulfill all pending requests (for testing)
    function autoFulfillAll() external onlyAdmin {
        for (uint256 i = 1; i <= _requestCounter; i++) {
            MockRequest storage request = mockRequests[i];
            if (!request.fulfilled) {
                _fulfillRequest(i);
            }
        }
    }
    
    /// @dev Set price for compatibility with existing tests
    function setPrice(uint256 price) external onlyAdmin {
        MOCK_COST_PER_REQUEST = price;
    }
    
    /// @dev Set consumer for compatibility with existing tests
    function setConsumer(address consumer) external onlyAdmin {
        // Mock implementation - consumer is not used
        // This function exists for compatibility with existing tests
    }
    
    /// @dev Fulfill function for compatibility with existing tests
    function fulfill(uint256 requestId, uint32 numWords) public onlyAdmin {
        MockRequest storage request = mockRequests[requestId];
        require(!request.fulfilled, "Request already fulfilled");
        
        // Generate mock random words
        uint256[] memory randomWords = new uint256[](numWords);
        for (uint32 i = 0; i < numWords; i++) {
            if (_nextRandomWord != 0) {
                // Use the configured next random word
                randomWords[i] = _nextRandomWord;
                _nextRandomWord = 0; // Reset after use
            } else {
                // Use default mock random words
                randomWords[i] = _mockRandomWords[i % _mockRandomWords.length] + requestId + i;
            }
        }
        
        // Mark as fulfilled
        request.fulfilled = true;
        
        emit MockRandomWordsFulfilled(requestId, randomWords);
        
        // Call the callback function on the requester
        (bool success, ) = request.requester.call(
            abi.encodeWithSignature("rawFulfillRandomWords(uint256,uint256[])", requestId, randomWords)
        );
        
        require(success, "Callback failed");
    }
    
    /// @dev Set next common for compatibility with existing tests
    function setNextCommon() external onlyAdmin {
        // Set next random word to generate COMMON (30-99 range)
        _nextRandomWord = 50; // 50 % 100 = 50, which is in COMMON range (30-99)
    }
    
    /// @dev Fulfill last request for compatibility with existing tests
    function fulfillLast() external onlyAdmin {
        if (_requestCounter > 0) {
            fulfill(_requestCounter, 1);
        }
    }
    
    /// @dev Set next rare for compatibility with existing tests
    function setNextRare() external onlyAdmin {
        // Set next random word to generate RARE (10-29 range)
        _nextRandomWord = 15; // 15 % 100 = 15, which is in RARE range (10-29)
    }
    
    /// @dev Set next legendary for compatibility with existing tests
    function setNextLegendary() external onlyAdmin {
        // Set next random word to generate LEGENDARY (0-9 range)
        _nextRandomWord = 5; // 5 % 100 = 5, which is in LEGENDARY range (0-9)
    }
    
    function lastRequestId() external view returns (uint256) {
        return _requestCounter;
    }
    
    /// @dev Get request price for compatibility with existing tests
    function reqPrice() external view returns (uint256) {
        return MOCK_COST_PER_REQUEST;
    }
    
    function getRequestStatus(uint256 requestId) external view returns (uint256 paid, bool fulfilled, uint256[] memory randomWords) {
        MockRequest storage request = mockRequests[requestId];
        paid = MOCK_COST_PER_REQUEST * request.numWords;
        fulfilled = request.fulfilled;
        randomWords = new uint256[](0); // Empty for simplicity
    }
    
    function withdraw(uint256 amount) external {
        // Mock implementation - just transfer to caller
        payable(msg.sender).transfer(amount);
    }
    
    function withdrawTo(address to, uint256 amount) external {
        // Mock implementation - just transfer to specified address
        payable(to).transfer(amount);
    }
    
    // Receive function to accept ETH
    receive() external payable {}
    
    // Fallback function to accept ETH
    fallback() external payable {}
}
