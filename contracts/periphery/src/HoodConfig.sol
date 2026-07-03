// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.21;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Ownable2Step} from "@openzeppelin/contracts/access/Ownable2Step.sol";

/**
 * @title HoodConfig
 * @notice The entire governance surface of IndexHood. Governance (the owner)
 *         can do exactly three things, each hard-bounded by immutable constants:
 *
 *         1. Set the annual streaming fee every index pays to the treasury,
 *            within [0, MAX_STREAMING_FEE_WAD].
 *         2. ADD stock tokens (with their Chainlink USD feed) to the allowlist.
 *            Add-only: tokens can never be removed and feeds can never be edited.
 *         3. Set the governance token and the minimum value-weight (in bps,
 *            capped at MAX_GOV_TOKEN_WEIGHT_BPS) that newly created indexes
 *            must allocate to it.
 *
 *         Nothing else in the protocol is governable. The treasury address is
 *         immutable; existing indexes are immutable in composition.
 */
contract HoodConfig is Ownable2Step {
    /* ============ Immutable bounds (not governable) ============ */

    /// @notice Hard cap on the annual streaming fee: 5.00% (1e18 = 100%).
    uint256 public constant MAX_STREAMING_FEE_WAD = 0.05e18;

    /// @notice Hard cap on the mandatory governance-token weight: 25.00%.
    uint256 public constant MAX_GOV_TOKEN_WEIGHT_BPS = 2_500;

    uint256 public constant BPS_DENOMINATOR = 10_000;

    /// @notice Protocol treasury — receives all streaming fees. Set once, forever.
    address public immutable treasury;

    /* ============ Governable state ============ */

    /// @notice Annual streaming fee (1e18 = 100%/yr) applied to every index.
    uint256 public streamingFeeWad;

    /// @notice token => Chainlink USD price feed. Nonzero feed == allowlisted.
    mapping(address => address) public priceFeedOf;

    /// @notice Enumeration of every token ever allowlisted.
    address[] public allowedTokens;

    /// @notice The (future) governance token new indexes may be required to hold.
    address public govToken;

    /// @notice Minimum value-weight of `govToken` in newly created indexes, in bps.
    uint256 public govTokenMinWeightBps;

    /* ============ Events ============ */

    event StreamingFeeSet(uint256 previousFeeWad, uint256 newFeeWad);
    event TokenAllowed(address indexed token, address indexed priceFeed);
    event GovTokenPolicySet(address indexed govToken, uint256 minWeightBps);

    /* ============ Errors ============ */

    error FeeExceedsMax(uint256 requested, uint256 max);
    error ZeroAddress();
    error TokenAlreadyAllowed(address token);
    error WeightExceedsMax(uint256 requested, uint256 max);
    error GovTokenNotAllowlisted(address token);

    /* ============ Constructor ============ */

    constructor(address _initialOwner, address _treasury, uint256 _initialFeeWad) Ownable(_initialOwner) {
        if (_treasury == address(0)) revert ZeroAddress();
        if (_initialFeeWad > MAX_STREAMING_FEE_WAD) revert FeeExceedsMax(_initialFeeWad, MAX_STREAMING_FEE_WAD);
        treasury = _treasury;
        streamingFeeWad = _initialFeeWad;
        emit StreamingFeeSet(0, _initialFeeWad);
    }

    /* ============ Governance power #1: streaming fee ============ */

    function setStreamingFee(uint256 _feeWad) external onlyOwner {
        if (_feeWad > MAX_STREAMING_FEE_WAD) revert FeeExceedsMax(_feeWad, MAX_STREAMING_FEE_WAD);
        emit StreamingFeeSet(streamingFeeWad, _feeWad);
        streamingFeeWad = _feeWad;
    }

    /* ============ Governance power #2: allowlist (add-only) ============ */

    function addAllowedToken(address _token, address _priceFeed) external onlyOwner {
        if (_token == address(0) || _priceFeed == address(0)) revert ZeroAddress();
        if (priceFeedOf[_token] != address(0)) revert TokenAlreadyAllowed(_token);
        priceFeedOf[_token] = _priceFeed;
        allowedTokens.push(_token);
        emit TokenAllowed(_token, _priceFeed);
    }

    /* ============ Governance power #3: gov-token inclusion policy ============ */

    function setGovTokenPolicy(address _govToken, uint256 _minWeightBps) external onlyOwner {
        if (_minWeightBps > MAX_GOV_TOKEN_WEIGHT_BPS) {
            revert WeightExceedsMax(_minWeightBps, MAX_GOV_TOKEN_WEIGHT_BPS);
        }
        if (_minWeightBps > 0 && priceFeedOf[_govToken] == address(0)) {
            revert GovTokenNotAllowlisted(_govToken);
        }
        govToken = _govToken;
        govTokenMinWeightBps = _minWeightBps;
        emit GovTokenPolicySet(_govToken, _minWeightBps);
    }

    /* ============ Views ============ */

    function isAllowed(address _token) external view returns (bool) {
        return priceFeedOf[_token] != address(0);
    }

    function allowedTokensCount() external view returns (uint256) {
        return allowedTokens.length;
    }

    function getAllowedTokens() external view returns (address[] memory) {
        return allowedTokens;
    }
}
