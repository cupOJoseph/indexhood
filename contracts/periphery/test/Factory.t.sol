// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.21;

import {BaseFixture, IControllerAdmin} from "./BaseFixture.sol";
import {IndexHoodFactory} from "../src/IndexHoodFactory.sol";
import {MockStockToken} from "../src/mocks/MockStockToken.sol";
import {ISetToken, IStreamingFeeModule} from "../src/interfaces/IExternal.sol";

contract FactoryTest is BaseFixture {
    /* ============ happy path ============ */

    function test_createIndex_registersAndInitializes() public {
        address set = _createSimpleIndex(alice);

        // registry
        assertTrue(factory.isHoodIndex(set));
        assertEq(factory.creatorOf(set), alice);
        assertEq(factory.indexCount(), 1);
        assertTrue(IControllerAdmin(controller).isSet(set));

        // manager is the shared restricted manager
        assertEq(ISetToken(set).manager(), address(manager));

        // both modules initialized
        assertTrue(ISetToken(set).isInitializedModule(basicIssuance));
        assertTrue(ISetToken(set).isInitializedModule(streamingFee));

        // fee state: treasury recipient, governance fee, bounded max
        (address recipient, uint256 maxFee, uint256 fee,) =
            IStreamingFeeModule(streamingFee).feeStates(set);
        assertEq(recipient, address(treasury));
        assertEq(fee, DEFAULT_FEE_WAD);
        assertEq(maxFee, 0.05e18 + 1);

        // composition
        address[] memory comps = ISetToken(set).getComponents();
        assertEq(comps.length, 2);
        assertEq(ISetToken(set).getDefaultPositionRealUnit(address(nvda)), 1e18);
    }

    function test_createIndex_emitsEvent() public {
        address[] memory components = new address[](1);
        components[0] = address(spy);
        uint256[] memory units = new uint256[](1);
        units[0] = 2e18;

        vm.expectEmit(false, true, false, true);
        emit IndexHoodFactory.IndexCreated(address(0), alice, "S&P Solo", "SOLO", DEFAULT_FEE_WAD);
        vm.prank(alice);
        factory.createIndex(components, units, "S&P Solo", "SOLO");
    }

    /* ============ validation ============ */

    function test_createIndex_rejectsNonAllowlisted() public {
        MockStockToken rogue = new MockStockToken("Rogue", "RGE");
        address[] memory components = new address[](2);
        components[0] = address(nvda);
        components[1] = address(rogue);
        uint256[] memory units = new uint256[](2);
        units[0] = 1e18;
        units[1] = 1e18;

        vm.expectRevert(
            abi.encodeWithSelector(IndexHoodFactory.TokenNotAllowed.selector, address(rogue))
        );
        factory.createIndex(components, units, "Bad", "BAD");
    }

    function test_createIndex_rejectsEmptyAndMismatched() public {
        vm.expectRevert(IndexHoodFactory.InvalidComponents.selector);
        factory.createIndex(new address[](0), new uint256[](0), "E", "E");

        address[] memory components = new address[](2);
        components[0] = address(nvda);
        components[1] = address(aapl);
        vm.expectRevert(IndexHoodFactory.InvalidComponents.selector);
        factory.createIndex(components, new uint256[](1), "E", "E");
    }

    function test_createIndex_rejectsTooManyComponents() public {
        uint256 n = factory.MAX_COMPONENTS() + 1;
        address[] memory components = new address[](n);
        uint256[] memory units = new uint256[](n);
        vm.expectRevert(IndexHoodFactory.InvalidComponents.selector);
        factory.createIndex(components, units, "E", "E");
    }

    function test_createIndex_rejectsZeroUnit() public {
        address[] memory components = new address[](1);
        components[0] = address(nvda);
        uint256[] memory units = new uint256[](1);
        units[0] = 0;
        vm.expectRevert(abi.encodeWithSelector(IndexHoodFactory.UnitOutOfRange.selector, 0));
        factory.createIndex(components, units, "E", "E");
    }

    function test_createIndex_rejectsDuplicateComponents() public {
        address[] memory components = new address[](2);
        components[0] = address(nvda);
        components[1] = address(nvda);
        uint256[] memory units = new uint256[](2);
        units[0] = 1e18;
        units[1] = 1e18;
        vm.expectRevert("Components must not have a duplicate");
        factory.createIndex(components, units, "Dup", "DUP");
    }

    function test_createIndex_rejectsStalePrice() public {
        nvdaFeed.set(180e8, block.timestamp - (3 days + 1));
        address[] memory components = new address[](1);
        components[0] = address(nvda);
        uint256[] memory units = new uint256[](1);
        units[0] = 1e18;
        vm.expectRevert(
            abi.encodeWithSelector(
                IndexHoodFactory.StalePrice.selector, address(nvda), block.timestamp - (3 days + 1)
            )
        );
        factory.createIndex(components, units, "Stale", "STL");
    }

    function test_createIndex_rejectsNonPositivePrice() public {
        nvdaFeed.set(0, block.timestamp);
        address[] memory components = new address[](1);
        components[0] = address(nvda);
        uint256[] memory units = new uint256[](1);
        units[0] = 1e18;
        vm.expectRevert(
            abi.encodeWithSelector(IndexHoodFactory.InvalidPrice.selector, address(nvda))
        );
        factory.createIndex(components, units, "Zero", "ZRO");
    }

    /* ============ gov token policy enforcement ============ */

    function _setGovPolicy(uint256 bps) internal {
        vm.prank(governance);
        config.setGovTokenPolicy(address(hood), bps);
    }

    function test_createIndex_enforcesGovMinWeight_reverts() public {
        _setGovPolicy(1_000); // 10% minimum

        // NVDA $180 * 1 + HOOD $5 * 1 => hood weight = 5/185 ≈ 2.7% < 10%
        address[] memory components = new address[](2);
        components[0] = address(nvda);
        components[1] = address(hood);
        uint256[] memory units = new uint256[](2);
        units[0] = 1e18;
        units[1] = 1e18;

        vm.expectRevert(
            abi.encodeWithSelector(IndexHoodFactory.GovTokenWeightTooLow.selector, 270, 1_000)
        );
        factory.createIndex(components, units, "Low Gov", "LGOV");
    }

    function test_createIndex_enforcesGovMinWeight_passes() public {
        _setGovPolicy(1_000); // 10%

        // NVDA $180 * 1 + HOOD $5 * 4 => 20/200 = 10.0% exactly
        address[] memory components = new address[](2);
        components[0] = address(nvda);
        components[1] = address(hood);
        uint256[] memory units = new uint256[](2);
        units[0] = 1e18;
        units[1] = 4e18;

        vm.prank(alice);
        address set = factory.createIndex(components, units, "Gov Index", "GOVX");
        assertTrue(factory.isHoodIndex(set));
    }

    function test_createIndex_govPolicy_missingGovTokenReverts() public {
        _setGovPolicy(500);
        address[] memory components = new address[](1);
        components[0] = address(nvda);
        uint256[] memory units = new uint256[](1);
        units[0] = 1e18;
        vm.expectRevert(
            abi.encodeWithSelector(IndexHoodFactory.GovTokenWeightTooLow.selector, 0, 500)
        );
        factory.createIndex(components, units, "No Gov", "NGOV");
    }

    function test_createIndex_preexistingIndexesUnaffectedByNewPolicy() public {
        address set = _createSimpleIndex(alice);
        _setGovPolicy(2_500);
        // existing index still fully functional
        _issue(set, bob, 1e18);
        assertEq(ISetToken(set).balanceOf(bob), 1e18);
    }

    function testFuzz_createIndex_govWeightEnforced(uint256 nvdaUnits, uint256 hoodUnits) public {
        nvdaUnits = bound(nvdaUnits, 1e6, 1_000e18);
        hoodUnits = bound(hoodUnits, 1e6, 1_000e18);
        _setGovPolicy(1_000);

        address[] memory components = new address[](2);
        components[0] = address(nvda);
        components[1] = address(hood);
        uint256[] memory units = new uint256[](2);
        units[0] = nvdaUnits;
        units[1] = hoodUnits;

        uint256 nvdaVal = nvdaUnits * 180;
        uint256 hoodVal = hoodUnits * 5;
        uint256 weightBps = (hoodVal * 10_000) / (nvdaVal + hoodVal);

        if (weightBps < 1_000) {
            vm.expectRevert();
            factory.createIndex(components, units, "F", "F");
        } else {
            address set = factory.createIndex(components, units, "F", "F");
            assertTrue(factory.isHoodIndex(set));
        }
    }

    /* ============ wiring ============ */

    function test_setManager_oneShot() public {
        vm.expectRevert(IndexHoodFactory.ManagerAlreadySet.selector);
        factory.setManager(address(0xbeef));
    }

    function test_setManager_onlyDeployer() public {
        IndexHoodFactory fresh = new IndexHoodFactory(
            config, factory.gatedCreator(), basicIssuance, streamingFee
        );
        vm.prank(alice);
        vm.expectRevert(IndexHoodFactory.OnlyDeployer.selector);
        fresh.setManager(address(manager));
    }
}
