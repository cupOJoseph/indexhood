// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.21;

import {BaseFixture, IControllerAdmin, IGatedCreatorAdmin} from "./BaseFixture.sol";
import {IGatedSetTokenCreator} from "../src/interfaces/IExternal.sol";

interface IOwnable {
    function owner() external view returns (address);
}

contract SystemSecurityTest is BaseFixture {
    /* ============ the gated creator is the only door ============ */

    function test_gatedCreator_rejectsDirectCalls() public {
        address[] memory components = new address[](1);
        components[0] = address(nvda);
        int256[] memory units = new int256[](1);
        units[0] = 1e18;
        address[] memory modules = new address[](1);
        modules[0] = basicIssuance;

        vm.prank(alice);
        vm.expectRevert("Only IndexHood factory");
        IGatedSetTokenCreator(gatedCreator).create(
            components, units, modules, alice, "Bypass", "BYP"
        );
    }

    function test_gatedCreator_factoryIsOneShot() public {
        vm.expectRevert("Factory already set");
        IGatedCreatorAdmin(gatedCreator).setFactory(address(0xbeef));
    }

    function test_controller_addSet_rejectsNonFactory() public {
        vm.prank(alice);
        vm.expectRevert("Only valid factories can call");
        IControllerAdmin(controller).addSet(address(0xdead));
    }

    /* ============ governance minimization ============ */

    function test_controller_ownershipRenounced() public view {
        // No one can ever add modules, factories, resources, or protocol fees.
        assertEq(IOwnable(controller).owner(), address(0));
    }

    function test_config_ownershipTransferIsTwoStep() public {
        vm.prank(governance);
        config.transferOwnership(alice);
        // still governance until accepted
        assertEq(config.owner(), governance);
        vm.prank(alice);
        config.acceptOwnership();
        assertEq(config.owner(), alice);
    }

    /* ============ creation requires manager wiring ============ */

    function test_factory_requiresManagerWired() public {
        // a mis-wired factory cannot create indexes
        address freshFactory = address(
            new /* unwired */ FactoryDeployer(address(config), gatedCreator, basicIssuance, streamingFee).f()
        );
        (bool ok, bytes memory ret) = freshFactory.call(
            abi.encodeWithSignature(
                "createIndex(address[],uint256[],string,string)",
                _single(address(nvda)),
                _singleU(1e18),
                "X",
                "X"
            )
        );
        assertFalse(ok);
        ret; // silence
    }

    function _single(address a) internal pure returns (address[] memory arr) {
        arr = new address[](1);
        arr[0] = a;
    }

    function _singleU(uint256 u) internal pure returns (uint256[] memory arr) {
        arr = new uint256[](1);
        arr[0] = u;
    }
}

import {IndexHoodFactory} from "../src/IndexHoodFactory.sol";
import {HoodConfig} from "../src/HoodConfig.sol";

contract FactoryDeployer {
    IndexHoodFactory public f;

    constructor(address config, address creator, address bim, address sfm) {
        f = new IndexHoodFactory(
            HoodConfig(config), IGatedSetTokenCreator(creator), bim, sfm
        );
    }
}
