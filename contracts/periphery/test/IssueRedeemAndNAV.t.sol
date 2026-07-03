// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.21;

import {BaseFixture} from "./BaseFixture.sol";
import {IndexNAVLens} from "../src/IndexNAVLens.sol";
import {ISetToken, IBasicIssuanceModule, IStreamingFeeModule} from "../src/interfaces/IExternal.sol";

contract IssueRedeemAndNAVTest is BaseFixture {
    address internal set;

    function setUp() public override {
        super.setUp();
        set = _createSimpleIndex(alice); // 1 NVDA ($180) + 1 AAPL ($260) per token
    }

    /* ============ issue / redeem ============ */

    function test_issue_pullsExactComponents() public {
        _issue(set, bob, 10e18);
        assertEq(ISetToken(set).balanceOf(bob), 10e18);
        assertEq(nvda.balanceOf(set), 10e18);
        assertEq(aapl.balanceOf(set), 10e18);
        assertEq(nvda.balanceOf(bob), 0);
    }

    function test_redeem_roundTrip() public {
        _issue(set, bob, 10e18);
        vm.prank(bob);
        IBasicIssuanceModule(basicIssuance).redeem(set, 10e18, bob);

        assertEq(ISetToken(set).balanceOf(bob), 0);
        assertEq(nvda.balanceOf(bob), 10e18);
        assertEq(aapl.balanceOf(bob), 10e18);
    }

    function testFuzz_issueRedeem_conservation(uint96 qty) public {
        uint256 quantity = bound(uint256(qty), 1e12, 1_000_000e18);
        _issue(set, bob, quantity);
        vm.prank(bob);
        IBasicIssuanceModule(basicIssuance).redeem(set, quantity, bob);
        // user gets back everything the module pulled (basic issuance is feeless)
        assertEq(nvda.balanceOf(bob), (quantity * 1e18) / 1e18);
        assertEq(ISetToken(set).balanceOf(bob), 0);
    }

    /* ============ ERC-8056 multiplier neutrality ============ */

    function test_uiMultiplierChange_doesNotAffectRawAccounting() public {
        _issue(set, bob, 10e18);

        // corporate action: 2:1 split -> multiplier 2e18, feed price halves
        nvda.setUiMultiplier(2e18);
        nvdaFeed.set(90e8, block.timestamp);

        // raw accounting unchanged — redeem still returns raw units
        vm.prank(bob);
        IBasicIssuanceModule(basicIssuance).redeem(set, 10e18, bob);
        assertEq(nvda.balanceOf(bob), 10e18);
        // UI view doubles
        assertEq(nvda.balanceOfUI(bob), 20e18);
    }

    /* ============ NAV lens ============ */

    function test_nav_perToken() public view {
        (uint256 nav,) = lens.navPerTokenUsdWad(set);
        assertEq(nav, 440e18); // $180 + $260
    }

    function test_nav_totalTracksSupply() public {
        _issue(set, bob, 10e18);
        (uint256 total,) = lens.totalNavUsdWad(set);
        assertEq(total, 4_400e18);
    }

    function test_nav_movesWithPrices() public {
        nvdaFeed.set(360e8, block.timestamp); // NVDA doubles
        (uint256 nav,) = lens.navPerTokenUsdWad(set);
        assertEq(nav, 620e18);
    }

    function test_nav_declinesAsFeesAccrue() public {
        _issue(set, bob, 10e18);
        (uint256 navBefore,) = lens.navPerTokenUsdWad(set);

        vm.warp(block.timestamp + 365 days);
        IStreamingFeeModule(streamingFee).accrueFee(set);

        (uint256 navAfter,) = lens.navPerTokenUsdWad(set);
        assertLt(navAfter, navBefore);
        // decline ≈ streaming fee
        assertApproxEqRel(navBefore - navAfter, (navBefore * DEFAULT_FEE_WAD) / 1e18, 0.01e18);
    }

    function test_breakdown_weightsSumToOne() public view {
        IndexNAVLens.ComponentView[] memory views_ = lens.breakdown(set);
        assertEq(views_.length, 2);
        assertEq(views_[0].token, address(nvda));
        assertEq(views_[0].priceUsdWad, 180e18);
        assertEq(views_[0].valueUsdWad, 180e18);
        // 180/440 = 40.90%, 260/440 = 59.09%
        assertEq(views_[0].weightBps, 4090);
        assertEq(views_[1].weightBps, 5909);
        assertApproxEqAbs(views_[0].weightBps + views_[1].weightBps, 10_000, 2);
    }

    function test_nav_reportsOldestFeedTimestamp() public {
        uint256 old = block.timestamp - 1 days;
        aaplFeed.set(260e8, old);
        (, uint256 oldest) = lens.navPerTokenUsdWad(set);
        assertEq(oldest, old);
    }
}
