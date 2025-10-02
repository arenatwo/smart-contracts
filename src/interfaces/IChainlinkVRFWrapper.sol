// SPDX-License-Identifier: MIT
pragma solidity ^0.8.22;

interface IChainlinkVRFWrapper {
    function requestRandomnessPayInNative(
        uint32 callbackGasLimit,
        uint16 requestConfirmations,
        uint32 numWords,
        bytes calldata extraArgs
    ) external payable returns (uint256 requestId);

    function calculateRequestPriceNative(
        uint32 callbackGasLimit,
        uint32 numWords
    ) external view returns (uint256);
}


