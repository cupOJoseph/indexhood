// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.21;

import {HoodConfig} from "./HoodConfig.sol";
import {IBasicIssuanceModule, IStreamingFeeModule} from "./interfaces/IExternal.sol";

interface IIndexRegistry {
    function isHoodIndex(address) external view returns (bool);
}

/**
 * @title HoodIndexManager
 * @notice The shared, restricted manager of every IndexHood index token.
 *
 *         A SetToken's manager normally has broad powers (add/remove modules,
 *         change manager, edit fees). By making this contract — which exposes
 *         exactly two flows — the manager of every index, those powers are
 *         burned by construction:
 *
 *         1. `initializeIndex` (factory-only, at creation): initializes the
 *            BasicIssuanceModule (no hooks) and the StreamingFeeModule with
 *            the treasury as recipient and the governance fee.
 *         2. `syncFee` (anyone): re-syncs an index's streaming fee to the
 *            current governance fee in HoodConfig — which is itself hard-capped.
 *
 *         There is no function to add or remove modules, change the manager,
 *         change the fee recipient, or set an arbitrary fee. Index composition
 *         and fee routing are therefore immutable.
 */
contract HoodIndexManager {
    /* ============ Constants ============ */

    /// @dev StreamingFeeModule enforces newFee < maxStreamingFeePercentage
    ///      (strict). +1 wei of headroom makes the inclusive governance cap
    ///      (exactly 5.00%) reachable. The real bound is HoodConfig's.
    uint256 public constant MODULE_MAX_FEE_WAD = 0.05e18 + 1;

    /* ============ Immutables ============ */

    address public immutable factory;
    HoodConfig public immutable config;
    IBasicIssuanceModule public immutable basicIssuanceModule;
    IStreamingFeeModule public immutable streamingFeeModule;

    /* ============ Events ============ */

    event IndexInitialized(address indexed setToken, uint256 streamingFeeWad);
    event FeeSynced(address indexed setToken, uint256 previousFeeWad, uint256 newFeeWad);

    /* ============ Errors ============ */

    error OnlyFactory();
    error NotHoodIndex(address setToken);
    error FeeAlreadySynced();

    constructor(
        address _factory,
        HoodConfig _config,
        IBasicIssuanceModule _basicIssuanceModule,
        IStreamingFeeModule _streamingFeeModule
    ) {
        factory = _factory;
        config = _config;
        basicIssuanceModule = _basicIssuanceModule;
        streamingFeeModule = _streamingFeeModule;
    }

    /* ============ Factory-only ============ */

    /// @notice Initialize both modules on a freshly created index.
    function initializeIndex(address _setToken) external {
        if (msg.sender != factory) revert OnlyFactory();

        basicIssuanceModule.initialize(_setToken, address(0));

        uint256 feeWad = config.streamingFeeWad();
        streamingFeeModule.initialize(
            _setToken,
            IStreamingFeeModule.FeeState({
                feeRecipient: config.treasury(),
                maxStreamingFeePercentage: MODULE_MAX_FEE_WAD,
                streamingFeePercentage: feeWad,
                lastStreamingFeeTimestamp: 0 // overwritten by the module
            })
        );

        emit IndexInitialized(_setToken, feeWad);
    }

    /* ============ Permissionless ============ */

    /// @notice Sync an index's streaming fee to the current governance fee.
    ///         Callable by anyone; fees accrue at the old rate first (module behavior).
    function syncFee(address _setToken) external {
        if (!IIndexRegistry(factory).isHoodIndex(_setToken)) revert NotHoodIndex(_setToken);

        uint256 target = config.streamingFeeWad();
        (,, uint256 current,) = streamingFeeModule.feeStates(_setToken);
        if (current == target) revert FeeAlreadySynced();

        streamingFeeModule.updateStreamingFee(_setToken, target);
        emit FeeSynced(_setToken, current, target);
    }
}
