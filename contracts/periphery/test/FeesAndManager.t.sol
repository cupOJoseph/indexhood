// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.21;

import {BaseFixture} from "./BaseFixture.sol";
import {HoodIndexManager} from "../src/HoodIndexManager.sol";
import {ISetToken, IStreamingFeeModule} from "../src/interfaces/IExternal.sol";

interface IStreamingFeeExtra {
    function getFee(address _setToken) external view returns (uint256);
}

contract FeesAndManagerTest is BaseFixture {
    address internal set;

    function setUp() public override {
        super.setUp();
        set = _createSimpleIndex(alice);
        _issue(set, bob, 100e18);
    }

    /* ============ streaming fee accrual ============ */

    function test_streamingFee_accruesToTreasury() public {
        uint256 supplyBefore = ISetToken(set).totalSupply();
        assertEq(ISetToken(set).balanceOf(address(treasury)), 0);

        vm.warp(block.timestamp + 365.25 days);
        IStreamingFeeModule(streamingFee).accrueFee(set);

        uint256 treasuryBal = ISetToken(set).balanceOf(address(treasury));
        // inflation = fee / (1 - fee); expected ≈ 0.95% of supply (± rounding)
        uint256 expected = (supplyBefore * DEFAULT_FEE_WAD) / (1e18 - DEFAULT_FEE_WAD);
        assertApproxEqRel(treasuryBal, expected, 0.001e18);

        // NAV per token declines correspondingly: position multiplier < 1e18
        assertLt(uint256(ISetToken(set).positionMultiplier()), 1e18);
        // holders keep their raw balance
        assertEq(ISetToken(set).balanceOf(bob), 100e18);
    }

    function test_streamingFee_zeroFeeAccruesNothing() public {
        vm.prank(governance);
        config.setStreamingFee(0);
        manager.syncFee(set);

        vm.warp(block.timestamp + 365 days);
        IStreamingFeeModule(streamingFee).accrueFee(set);
        assertEq(ISetToken(set).balanceOf(address(treasury)), 0);
    }

    /* ============ fee sync ============ */

    function test_syncFee_followsGovernance() public {
        vm.prank(governance);
        config.setStreamingFee(0.03e18);

        manager.syncFee(set); // permissionless
        (,, uint256 fee,) = IStreamingFeeModule(streamingFee).feeStates(set);
        assertEq(fee, 0.03e18);
    }

    function test_syncFee_atExactCap() public {
        vm.prank(governance);
        config.setStreamingFee(0.05e18); // inclusive cap
        manager.syncFee(set);
        (,, uint256 fee,) = IStreamingFeeModule(streamingFee).feeStates(set);
        assertEq(fee, 0.05e18);
    }

    function test_syncFee_noopReverts() public {
        vm.expectRevert(HoodIndexManager.FeeAlreadySynced.selector);
        manager.syncFee(set);
    }

    function test_syncFee_rejectsForeignSet() public {
        vm.expectRevert(
            abi.encodeWithSelector(HoodIndexManager.NotHoodIndex.selector, address(0xdead))
        );
        manager.syncFee(address(0xdead));
    }

    function test_syncFee_accruesAtOldRateFirst() public {
        vm.warp(block.timestamp + 180 days);
        vm.prank(governance);
        config.setStreamingFee(0.05e18);
        manager.syncFee(set); // module accrues at 0.95% for the elapsed period first
        assertGt(ISetToken(set).balanceOf(address(treasury)), 0);
    }

    /* ============ manager restriction (immutability) ============ */

    function test_manager_initializeIndex_onlyFactory() public {
        vm.prank(alice);
        vm.expectRevert(HoodIndexManager.OnlyFactory.selector);
        manager.initializeIndex(set);
    }

    function test_setToken_managerIsLockedContract() public {
        assertEq(ISetToken(set).manager(), address(manager));
        // HoodIndexManager exposes no setManager/addModule/removeModule passthrough:
        (bool ok,) = address(manager).call(
            abi.encodeWithSignature("setManager(address,address)", set, alice)
        );
        assertFalse(ok);
        (ok,) = address(manager).call(abi.encodeWithSignature("addModule(address,address)", set, alice));
        assertFalse(ok);
        (ok,) = address(manager).call(
            abi.encodeWithSignature("updateFeeRecipient(address,address)", set, alice)
        );
        assertFalse(ok);
        // and direct calls to the SetToken from non-manager revert
        (ok,) = set.call(abi.encodeWithSignature("setManager(address)", alice));
        assertFalse(ok);
    }

    function test_feeRecipient_isAlwaysTreasury() public view {
        (address recipient,,,) = IStreamingFeeModule(streamingFee).feeStates(set);
        assertEq(recipient, address(treasury));
    }
}
