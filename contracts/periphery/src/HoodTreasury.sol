// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.21;

import {Ownable} from "@openzeppelin/contracts/access/Ownable.sol";
import {Ownable2Step} from "@openzeppelin/contracts/access/Ownable2Step.sol";
import {IERC20} from "@openzeppelin/contracts/token/ERC20/IERC20.sol";
import {SafeERC20} from "@openzeppelin/contracts/token/ERC20/utils/SafeERC20.sol";

/**
 * @title HoodTreasury
 * @notice Receives streaming fees (as index tokens) from every IndexHood index.
 *         Governance owns it and can sweep any token or native balance out.
 */
contract HoodTreasury is Ownable2Step {
    using SafeERC20 for IERC20;

    event Swept(address indexed token, address indexed to, uint256 amount);

    error ZeroAddress();
    error NativeTransferFailed();

    constructor(address _initialOwner) Ownable(_initialOwner) {}

    receive() external payable {}

    /// @notice Sweep an ERC-20 (use address(0) for native gas token) to `_to`.
    function sweep(address _token, address _to, uint256 _amount) external onlyOwner {
        if (_to == address(0)) revert ZeroAddress();
        if (_token == address(0)) {
            (bool ok,) = _to.call{value: _amount}("");
            if (!ok) revert NativeTransferFailed();
        } else {
            IERC20(_token).safeTransfer(_to, _amount);
        }
        emit Swept(_token, _to, _amount);
    }
}
