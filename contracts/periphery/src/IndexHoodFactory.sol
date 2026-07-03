// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.21;

import {HoodConfig} from "./HoodConfig.sol";
import {HoodIndexManager} from "./HoodIndexManager.sol";
import {
    IGatedSetTokenCreator,
    IAggregatorV3,
    IERC20MetadataLike
} from "./interfaces/IExternal.sol";

/**
 * @title IndexHoodFactory
 * @notice Permissionless entry point for creating index tokens from Robinhood
 *         stock tokens. Enforces, at creation time:
 *
 *         - every component is on the governance allowlist (has a price feed);
 *         - component prices are fresh (Chainlink, includes ERC-8056 multiplier);
 *         - if a governance-token policy is active, the index allocates at
 *           least `govTokenMinWeightBps` of its creation value to the gov token.
 *
 *         Created indexes are managed by the shared HoodIndexManager, making
 *         their composition and fee routing immutable after creation.
 */
contract IndexHoodFactory {
    /* ============ Constants ============ */

    /// @notice Reject creations priced against feeds older than this.
    ///         (3 days: stock feeds can pause over weekends/market holidays.)
    uint256 public constant MAX_PRICE_AGE = 3 days;

    uint256 public constant MAX_COMPONENTS = 20;

    /* ============ Immutables / wiring ============ */

    HoodConfig public immutable config;
    IGatedSetTokenCreator public immutable gatedCreator;
    address public immutable basicIssuanceModule;
    address public immutable streamingFeeModule;
    address public immutable deployer;

    /// @notice Shared restricted manager for all indexes (one-shot wired).
    address public manager;

    /* ============ Registry ============ */

    address[] public allIndexes;
    mapping(address => bool) public isHoodIndex;
    mapping(address => address) public creatorOf;

    /* ============ Events ============ */

    event ManagerSet(address indexed manager);
    /// @dev Composition (components/units) is intentionally not duplicated in
    ///      the event — indexers read it from the SetToken at the creation
    ///      block via getComponents()/getDefaultPositionRealUnit().
    event IndexCreated(
        address indexed setToken,
        address indexed creator,
        string name,
        string symbol,
        uint256 streamingFeeWad
    );

    /* ============ Errors ============ */

    error OnlyDeployer();
    error ManagerAlreadySet();
    error ManagerNotSet();
    error ZeroAddress();
    error InvalidComponents();
    error TokenNotAllowed(address token);
    error UnitOutOfRange(uint256 unit);
    error StalePrice(address token, uint256 updatedAt);
    error InvalidPrice(address token);
    error GovTokenWeightTooLow(uint256 weightBps, uint256 minWeightBps);

    constructor(
        HoodConfig _config,
        IGatedSetTokenCreator _gatedCreator,
        address _basicIssuanceModule,
        address _streamingFeeModule
    ) {
        if (
            address(_config) == address(0) || address(_gatedCreator) == address(0)
                || _basicIssuanceModule == address(0) || _streamingFeeModule == address(0)
        ) revert ZeroAddress();
        config = _config;
        gatedCreator = _gatedCreator;
        basicIssuanceModule = _basicIssuanceModule;
        streamingFeeModule = _streamingFeeModule;
        deployer = msg.sender;
    }

    /// @notice One-shot wiring of the shared HoodIndexManager.
    function setManager(address _manager) external {
        if (msg.sender != deployer) revert OnlyDeployer();
        if (manager != address(0)) revert ManagerAlreadySet();
        if (_manager == address(0)) revert ZeroAddress();
        manager = _manager;
        emit ManagerSet(_manager);
    }

    /* ============ Create ============ */

    /**
     * @notice Create a new index token.
     * @param _components  Allowlisted component tokens (no duplicates).
     * @param _units       Component base units per 1e18 (one whole) index token.
     * @param _name        ERC-20 name of the index token.
     * @param _symbol      ERC-20 symbol of the index token.
     * @return setToken    Address of the created index token.
     */
    function createIndex(
        address[] calldata _components,
        uint256[] calldata _units,
        string calldata _name,
        string calldata _symbol
    ) external returns (address setToken) {
        if (manager == address(0)) revert ManagerNotSet();

        int256[] memory units = _validateAndPrice(_components, _units);

        address[] memory modules = new address[](2);
        modules[0] = basicIssuanceModule;
        modules[1] = streamingFeeModule;

        setToken = gatedCreator.create(_components, units, modules, manager, _name, _symbol);
        HoodIndexManager(manager).initializeIndex(setToken);

        allIndexes.push(setToken);
        isHoodIndex[setToken] = true;
        creatorOf[setToken] = msg.sender;

        emit IndexCreated(setToken, msg.sender, _name, _symbol, config.streamingFeeWad());
    }

    /* ============ Views ============ */

    function indexCount() external view returns (uint256) {
        return allIndexes.length;
    }

    function getAllIndexes() external view returns (address[] memory) {
        return allIndexes;
    }

    /// @dev Validates component list, prices every component against its
    ///      allowlisted feed, and enforces the gov-token inclusion policy.
    function _validateAndPrice(address[] calldata _components, uint256[] calldata _units)
        internal
        view
        returns (int256[] memory units)
    {
        uint256 n = _components.length;
        if (n == 0 || n != _units.length || n > MAX_COMPONENTS) revert InvalidComponents();

        units = new int256[](n);
        uint256 totalValueWad;
        uint256 govValueWad;
        address govToken = config.govToken();

        for (uint256 i; i < n; ++i) {
            uint256 unit = _units[i];
            if (unit == 0 || unit > uint256(type(int256).max)) revert UnitOutOfRange(unit);
            units[i] = int256(unit);

            uint256 valueWad = _componentValueWad(_components[i], unit);
            totalValueWad += valueWad;
            if (_components[i] == govToken) govValueWad = valueWad;
        }

        // Governance-token inclusion policy (creation-time, value-weighted).
        uint256 minBps = config.govTokenMinWeightBps();
        if (minBps > 0) {
            uint256 weightBps = totalValueWad == 0 ? 0 : (govValueWad * config.BPS_DENOMINATOR()) / totalValueWad;
            if (weightBps < minBps) revert GovTokenWeightTooLow(weightBps, minBps);
        }
    }

    /// @notice USD value (18 decimals) of `_unit` base units of `_token`,
    ///         using its allowlisted Chainlink feed (multiplier-inclusive).
    function _componentValueWad(address _token, uint256 _unit) internal view returns (uint256) {
        address feed = config.priceFeedOf(_token);
        if (feed == address(0)) revert TokenNotAllowed(_token);

        (, int256 answer,, uint256 updatedAt,) = IAggregatorV3(feed).latestRoundData();
        if (answer <= 0) revert InvalidPrice(_token);
        if (block.timestamp > updatedAt + MAX_PRICE_AGE) revert StalePrice(_token, updatedAt);

        uint8 feedDecimals = IAggregatorV3(feed).decimals();
        uint8 tokenDecimals = IERC20MetadataLike(_token).decimals();

        // valueWad = unit(tokenDec) * 10^(18-tokenDec) * price / 10^feedDec
        return (_unit * 10 ** (18 - tokenDecimals) * uint256(answer)) / 10 ** feedDecimals;
    }
}
