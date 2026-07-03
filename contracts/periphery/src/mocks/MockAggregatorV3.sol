// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.21;

/**
 * @title MockAggregatorV3
 * @notice Settable Chainlink-style USD feed (8 decimals by default). Mirrors
 *         Robinhood Chain stock feeds: the answer already includes the
 *         ERC-8056 corporate-action multiplier.
 */
contract MockAggregatorV3 {
    uint8 public immutable decimals;
    int256 public answer;
    uint256 public updatedAt;
    uint80 public roundId;

    constructor(uint8 _decimals, int256 _answer) {
        decimals = _decimals;
        answer = _answer;
        updatedAt = block.timestamp;
        roundId = 1;
    }

    function set(int256 _answer, uint256 _updatedAt) external {
        answer = _answer;
        updatedAt = _updatedAt;
        roundId += 1;
    }

    function latestRoundData()
        external
        view
        returns (uint80, int256, uint256, uint256, uint80)
    {
        return (roundId, answer, updatedAt, updatedAt, roundId);
    }
}
