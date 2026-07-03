// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.21;

import {ERC20} from "@openzeppelin/contracts/token/ERC20/ERC20.sol";

/**
 * @title MockStockToken
 * @notice Test double for a Robinhood Chain stock token: standard ERC-20
 *         (18 decimals) implementing the ERC-8056 Scaled UI Amount extension.
 *         Raw balances/totalSupply never change with the multiplier — exactly
 *         like the real tokens.
 */
contract MockStockToken is ERC20 {
    uint256 private _uiMultiplier = 1e18;

    event UIMultiplierUpdated(uint256 oldMultiplier, uint256 newMultiplier, uint256 effectiveAtTimestamp);

    constructor(string memory name_, string memory symbol_) ERC20(name_, symbol_) {}

    function mint(address to, uint256 amount) external {
        _mint(to, amount);
    }

    /* ============ ERC-8056 ============ */

    function uiMultiplier() external view returns (uint256) {
        return _uiMultiplier;
    }

    function setUiMultiplier(uint256 newMultiplier) external {
        emit UIMultiplierUpdated(_uiMultiplier, newMultiplier, block.timestamp);
        _uiMultiplier = newMultiplier;
    }

    function balanceOfUI(address account) external view returns (uint256) {
        return (balanceOf(account) * _uiMultiplier) / 1e18;
    }

    function totalSupplyUI() external view returns (uint256) {
        return (totalSupply() * _uiMultiplier) / 1e18;
    }
}
