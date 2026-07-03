// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.21;

/// @notice Minimal 0.8.x ABI views over the vendored 0.6.10 core + chain infra.

/* ============ Set Protocol core (0.6.10, ABI-compatible) ============ */

interface ISetToken {
    function manager() external view returns (address);
    function getComponents() external view returns (address[] memory);
    function getDefaultPositionRealUnit(address _component) external view returns (int256);
    function positionMultiplier() external view returns (int256);
    function totalSupply() external view returns (uint256);
    function balanceOf(address) external view returns (uint256);
    function name() external view returns (string memory);
    function symbol() external view returns (string memory);
    function isInitializedModule(address _module) external view returns (bool);
}

interface IControllerLike {
    function isSet(address _setToken) external view returns (bool);
    function owner() external view returns (address);
}

interface IGatedSetTokenCreator {
    function create(
        address[] memory _components,
        int256[] memory _units,
        address[] memory _modules,
        address _manager,
        string memory _name,
        string memory _symbol
    ) external returns (address);

    function factory() external view returns (address);
}

interface IBasicIssuanceModule {
    function initialize(address _setToken, address _preIssueHook) external;
    function issue(address _setToken, uint256 _quantity, address _to) external;
    function redeem(address _setToken, uint256 _quantity, address _to) external;
    function getRequiredComponentUnitsForIssue(address _setToken, uint256 _quantity)
        external
        view
        returns (address[] memory, uint256[] memory);
}

interface IStreamingFeeModule {
    struct FeeState {
        address feeRecipient;
        uint256 maxStreamingFeePercentage;
        uint256 streamingFeePercentage;
        uint256 lastStreamingFeeTimestamp;
    }

    function initialize(address _setToken, FeeState memory _settings) external;

    /// @dev Public mapping getter — returns the FeeState tuple.
    function feeStates(address _setToken)
        external
        view
        returns (
            address feeRecipient,
            uint256 maxStreamingFeePercentage,
            uint256 streamingFeePercentage,
            uint256 lastStreamingFeeTimestamp
        );

    function updateStreamingFee(address _setToken, uint256 _newFee) external;
    function accrueFee(address _setToken) external;
}

/* ============ Chainlink ============ */

interface IAggregatorV3 {
    function decimals() external view returns (uint8);
    function latestRoundData()
        external
        view
        returns (uint80 roundId, int256 answer, uint256 startedAt, uint256 updatedAt, uint80 answeredInRound);
}

/* ============ Robinhood stock tokens (ERC-8056) ============ */

interface IScaledUIAmount {
    function uiMultiplier() external view returns (uint256);
    function balanceOfUI(address account) external view returns (uint256);
    function totalSupplyUI() external view returns (uint256);
}

interface IERC20MetadataLike {
    function decimals() external view returns (uint8);
    function symbol() external view returns (string memory);
    function name() external view returns (string memory);
}
