// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.21;

import {HoodConfig} from "./HoodConfig.sol";
import {ISetToken, IAggregatorV3, IERC20MetadataLike} from "./interfaces/IExternal.sol";

/**
 * @title IndexNAVLens
 * @notice Read-only valuation helper for IndexHood indexes, used by the app
 *         and indexer. Prices come from the per-asset Chainlink feeds, which
 *         already include the ERC-8056 corporate-action multiplier — so no
 *         multiplier adjustment is applied here (per Robinhood Chain docs).
 *
 *         `getDefaultPositionRealUnit` reflects the streaming-fee position
 *         multiplier, so NAV per index token correctly declines as fees accrue.
 */
contract IndexNAVLens {
    HoodConfig public immutable config;

    error NoFeed(address token);
    error InvalidPrice(address token);

    struct ComponentView {
        address token;
        string symbol;
        uint256 unitWad; // base units per 1e18 index token
        uint256 priceUsdWad; // USD per whole token, 18 decimals
        uint256 valueUsdWad; // USD value per 1e18 index token, 18 decimals
        uint256 weightBps; // share of NAV, basis points
        uint256 priceUpdatedAt;
    }

    constructor(HoodConfig _config) {
        config = _config;
    }

    /// @notice NAV per whole index token in USD (18 decimals) and the oldest
    ///         feed timestamp used (caller decides staleness policy).
    function navPerTokenUsdWad(address _setToken)
        public
        view
        returns (uint256 navWad, uint256 oldestUpdatedAt)
    {
        ISetToken set = ISetToken(_setToken);
        address[] memory components = set.getComponents();
        oldestUpdatedAt = type(uint256).max;

        for (uint256 i; i < components.length; ++i) {
            (uint256 valueWad,, uint256 updatedAt) = _componentValue(set, components[i]);
            navWad += valueWad;
            if (updatedAt < oldestUpdatedAt) oldestUpdatedAt = updatedAt;
        }
    }

    /// @notice Total NAV of the index (supply × NAV per token), USD 18 decimals.
    function totalNavUsdWad(address _setToken) external view returns (uint256 totalWad, uint256 oldestUpdatedAt) {
        (uint256 navWad, uint256 oldest) = navPerTokenUsdWad(_setToken);
        totalWad = (navWad * ISetToken(_setToken).totalSupply()) / 1e18;
        oldestUpdatedAt = oldest;
    }

    /// @notice Full composition breakdown for the explorer.
    function breakdown(address _setToken) external view returns (ComponentView[] memory views_) {
        ISetToken set = ISetToken(_setToken);
        address[] memory components = set.getComponents();
        views_ = new ComponentView[](components.length);

        uint256 navWad;
        for (uint256 i; i < components.length; ++i) {
            (uint256 valueWad, uint256 priceWad, uint256 updatedAt) = _componentValue(set, components[i]);
            navWad += valueWad;
            views_[i] = ComponentView({
                token: components[i],
                symbol: IERC20MetadataLike(components[i]).symbol(),
                unitWad: _realUnit(set, components[i]),
                priceUsdWad: priceWad,
                valueUsdWad: valueWad,
                weightBps: 0, // filled below once navWad is known
                priceUpdatedAt: updatedAt
            });
        }
        if (navWad > 0) {
            for (uint256 i; i < views_.length; ++i) {
                views_[i].weightBps = (views_[i].valueUsdWad * 10_000) / navWad;
            }
        }
    }

    /* ============ Internal ============ */

    function _realUnit(ISetToken _set, address _token) internal view returns (uint256) {
        int256 unit = _set.getDefaultPositionRealUnit(_token);
        return unit <= 0 ? 0 : uint256(unit);
    }

    function _componentValue(ISetToken _set, address _token)
        internal
        view
        returns (uint256 valueWad, uint256 priceWad, uint256 updatedAt)
    {
        address feed = config.priceFeedOf(_token);
        if (feed == address(0)) revert NoFeed(_token);

        (, int256 answer,, uint256 updatedAt_,) = IAggregatorV3(feed).latestRoundData();
        if (answer <= 0) revert InvalidPrice(_token);
        updatedAt = updatedAt_;

        uint8 feedDecimals = IAggregatorV3(feed).decimals();
        uint8 tokenDecimals = IERC20MetadataLike(_token).decimals();

        priceWad = (uint256(answer) * 1e18) / 10 ** feedDecimals;
        uint256 unit = _realUnit(_set, _token);
        valueWad = (unit * 10 ** (18 - tokenDecimals) * uint256(answer)) / 10 ** feedDecimals;
    }
}
