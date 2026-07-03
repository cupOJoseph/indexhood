// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.21;

import {BaseFixture} from "./BaseFixture.sol";
import {HoodConfig} from "../src/HoodConfig.sol";
import {HoodTreasury} from "../src/HoodTreasury.sol";
import {MockStockToken} from "../src/mocks/MockStockToken.sol";
import {MockAggregatorV3} from "../src/mocks/MockAggregatorV3.sol";

contract HoodConfigTest is BaseFixture {
    /* ============ constructor ============ */

    function test_constructor_setsState() public view {
        assertEq(config.owner(), governance);
        assertEq(config.treasury(), address(treasury));
        assertEq(config.streamingFeeWad(), DEFAULT_FEE_WAD);
    }

    function test_constructor_revertsOnExcessiveFee() public {
        vm.expectRevert(
            abi.encodeWithSelector(HoodConfig.FeeExceedsMax.selector, 0.05e18 + 1, 0.05e18)
        );
        new HoodConfig(governance, address(treasury), 0.05e18 + 1);
    }

    function test_constructor_revertsOnZeroTreasury() public {
        vm.expectRevert(HoodConfig.ZeroAddress.selector);
        new HoodConfig(governance, address(0), 0);
    }

    /* ============ power #1: streaming fee ============ */

    function test_setStreamingFee_withinBounds() public {
        vm.prank(governance);
        config.setStreamingFee(0.02e18);
        assertEq(config.streamingFeeWad(), 0.02e18);
    }

    function test_setStreamingFee_atExactCap() public {
        vm.prank(governance);
        config.setStreamingFee(0.05e18);
        assertEq(config.streamingFeeWad(), 0.05e18);
    }

    function test_setStreamingFee_revertsAboveCap() public {
        vm.prank(governance);
        vm.expectRevert(
            abi.encodeWithSelector(HoodConfig.FeeExceedsMax.selector, 0.05e18 + 1, 0.05e18)
        );
        config.setStreamingFee(0.05e18 + 1);
    }

    function test_setStreamingFee_onlyOwner() public {
        vm.prank(alice);
        vm.expectRevert();
        config.setStreamingFee(0.01e18);
    }

    function testFuzz_setStreamingFee_boundsHold(uint256 fee) public {
        uint256 max = config.MAX_STREAMING_FEE_WAD();
        vm.prank(governance);
        if (fee > max) {
            vm.expectRevert();
            config.setStreamingFee(fee);
        } else {
            config.setStreamingFee(fee);
            assertEq(config.streamingFeeWad(), fee);
        }
    }

    /* ============ power #2: allowlist (add-only) ============ */

    function test_addAllowedToken() public {
        MockStockToken t = new MockStockToken("Micron", "MU");
        MockAggregatorV3 f = new MockAggregatorV3(8, 100e8);
        uint256 before = config.allowedTokensCount();

        vm.prank(governance);
        config.addAllowedToken(address(t), address(f));

        assertTrue(config.isAllowed(address(t)));
        assertEq(config.priceFeedOf(address(t)), address(f));
        assertEq(config.allowedTokensCount(), before + 1);
    }

    function test_addAllowedToken_rejectsDuplicates() public {
        vm.prank(governance);
        vm.expectRevert(
            abi.encodeWithSelector(HoodConfig.TokenAlreadyAllowed.selector, address(nvda))
        );
        config.addAllowedToken(address(nvda), address(nvdaFeed));
    }

    function test_addAllowedToken_rejectsZeroAddresses() public {
        vm.startPrank(governance);
        vm.expectRevert(HoodConfig.ZeroAddress.selector);
        config.addAllowedToken(address(0), address(nvdaFeed));
        vm.expectRevert(HoodConfig.ZeroAddress.selector);
        config.addAllowedToken(address(nvda), address(0));
        vm.stopPrank();
    }

    function test_addAllowedToken_onlyOwner() public {
        vm.prank(alice);
        vm.expectRevert();
        config.addAllowedToken(address(1), address(2));
    }

    function test_allowlist_hasNoRemovalPath() public {
        // The governance surface is add-only by construction: assert no
        // state-mutating selector exists that could remove or re-point a feed.
        // (Compile-time guarantee; this documents it at runtime.)
        assertTrue(config.isAllowed(address(nvda)));
        // No removeAllowedToken / setPriceFeed function exists on HoodConfig.
        (bool ok,) = address(config).call(abi.encodeWithSignature("removeAllowedToken(address)", address(nvda)));
        assertFalse(ok);
        (ok,) = address(config).call(
            abi.encodeWithSignature("setPriceFeed(address,address)", address(nvda), address(0xdead))
        );
        assertFalse(ok);
        assertEq(config.priceFeedOf(address(nvda)), address(nvdaFeed));
    }

    /* ============ power #3: gov token policy ============ */

    function test_setGovTokenPolicy() public {
        vm.prank(governance);
        config.setGovTokenPolicy(address(hood), 1_000);
        assertEq(config.govToken(), address(hood));
        assertEq(config.govTokenMinWeightBps(), 1_000);
    }

    function test_setGovTokenPolicy_atExactCap() public {
        vm.prank(governance);
        config.setGovTokenPolicy(address(hood), 2_500);
        assertEq(config.govTokenMinWeightBps(), 2_500);
    }

    function test_setGovTokenPolicy_revertsAboveCap() public {
        vm.prank(governance);
        vm.expectRevert(
            abi.encodeWithSelector(HoodConfig.WeightExceedsMax.selector, 2_501, 2_500)
        );
        config.setGovTokenPolicy(address(hood), 2_501);
    }

    function test_setGovTokenPolicy_requiresAllowlistedToken() public {
        MockStockToken rogue = new MockStockToken("Rogue", "RGE");
        vm.prank(governance);
        vm.expectRevert(
            abi.encodeWithSelector(HoodConfig.GovTokenNotAllowlisted.selector, address(rogue))
        );
        config.setGovTokenPolicy(address(rogue), 100);
    }

    function test_setGovTokenPolicy_zeroWeightDisablesPolicy() public {
        vm.startPrank(governance);
        config.setGovTokenPolicy(address(hood), 1_000);
        config.setGovTokenPolicy(address(0), 0);
        vm.stopPrank();
        assertEq(config.govTokenMinWeightBps(), 0);
    }

    function test_setGovTokenPolicy_onlyOwner() public {
        vm.prank(alice);
        vm.expectRevert();
        config.setGovTokenPolicy(address(hood), 100);
    }

    /* ============ treasury ============ */

    function test_treasury_sweepOnlyOwner() public {
        nvda.mint(address(treasury), 5e18);
        vm.prank(alice);
        vm.expectRevert();
        treasury.sweep(address(nvda), alice, 5e18);

        vm.prank(governance);
        treasury.sweep(address(nvda), governance, 5e18);
        assertEq(nvda.balanceOf(governance), 5e18);
    }
}
