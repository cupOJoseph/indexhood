// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.21;

import {Test} from "forge-std/Test.sol";
import {HoodConfig} from "../src/HoodConfig.sol";
import {HoodTreasury} from "../src/HoodTreasury.sol";
import {HoodIndexManager} from "../src/HoodIndexManager.sol";
import {IndexHoodFactory} from "../src/IndexHoodFactory.sol";
import {IndexNAVLens} from "../src/IndexNAVLens.sol";
import {MockStockToken} from "../src/mocks/MockStockToken.sol";
import {MockAggregatorV3} from "../src/mocks/MockAggregatorV3.sol";
import {
    ISetToken,
    IControllerLike,
    IGatedSetTokenCreator,
    IBasicIssuanceModule,
    IStreamingFeeModule
} from "../src/interfaces/IExternal.sol";

interface IControllerAdmin {
    function initialize(
        address[] memory _factories,
        address[] memory _modules,
        address[] memory _resources,
        uint256[] memory _resourceIds
    ) external;

    function renounceOwnership() external;
    function isSet(address) external view returns (bool);
    function isModule(address) external view returns (bool);
    function addSet(address) external;
}

interface IGatedCreatorAdmin {
    function setFactory(address) external;
}

/**
 * @notice Deploys the full system: unmodified 0.6.10 core (from compiled
 *         artifacts in contracts/core) + 0.8.21 periphery, wired exactly as
 *         the production deploy script does.
 */
abstract contract BaseFixture is Test {
    // actors
    address internal governance = makeAddr("governance");
    address internal alice = makeAddr("alice");
    address internal bob = makeAddr("bob");

    // core (0.6.10, deployed from artifacts)
    address internal controller;
    address internal gatedCreator;
    address internal basicIssuance;
    address internal streamingFee;

    // periphery
    HoodTreasury internal treasury;
    HoodConfig internal config;
    IndexHoodFactory internal factory;
    HoodIndexManager internal manager;
    IndexNAVLens internal lens;

    // mock market: 4 stock tokens + gov token, USD feeds (8 decimals)
    MockStockToken internal nvda;
    MockStockToken internal aapl;
    MockStockToken internal tsla;
    MockStockToken internal spy;
    MockStockToken internal hood; // future governance token
    MockAggregatorV3 internal nvdaFeed;
    MockAggregatorV3 internal aaplFeed;
    MockAggregatorV3 internal tslaFeed;
    MockAggregatorV3 internal spyFeed;
    MockAggregatorV3 internal hoodFeed;

    uint256 internal constant DEFAULT_FEE_WAD = 0.0095e18; // 0.95%/yr

    string internal constant CORE = "../core/out/";

    function setUp() public virtual {
        // start at a sane, nonzero timestamp so feed freshness math works
        vm.warp(1_760_000_000);

        // ---- periphery pre-reqs
        treasury = new HoodTreasury(governance);
        config = new HoodConfig(governance, address(treasury), DEFAULT_FEE_WAD);

        // ---- audited core from artifacts (constructor args appended)
        controller = _deployCode(
            string.concat(CORE, "Controller.sol/Controller.json"), abi.encode(address(treasury))
        );
        basicIssuance = _deployCode(
            string.concat(CORE, "BasicIssuanceModule.sol/BasicIssuanceModule.json"), abi.encode(controller)
        );
        streamingFee = _deployCode(
            string.concat(CORE, "StreamingFeeModule.sol/StreamingFeeModule.json"), abi.encode(controller)
        );
        gatedCreator = _deployCode(
            string.concat(CORE, "GatedSetTokenCreator.sol/GatedSetTokenCreator.json"), abi.encode(controller)
        );

        // ---- periphery
        factory = new IndexHoodFactory(
            config, IGatedSetTokenCreator(gatedCreator), basicIssuance, streamingFee
        );
        manager = new HoodIndexManager(
            address(factory),
            config,
            IBasicIssuanceModule(basicIssuance),
            IStreamingFeeModule(streamingFee)
        );
        factory.setManager(address(manager));
        IGatedCreatorAdmin(gatedCreator).setFactory(address(factory));
        lens = new IndexNAVLens(config);

        // ---- wire controller: our gated creator is the ONLY factory
        address[] memory factories = new address[](1);
        factories[0] = gatedCreator;
        address[] memory modules = new address[](2);
        modules[0] = basicIssuance;
        modules[1] = streamingFee;
        IControllerAdmin(controller).initialize(factories, modules, new address[](0), new uint256[](0));
        // governance minimization: controller ownership is burned after wiring
        IControllerAdmin(controller).renounceOwnership();

        // ---- mock market
        (nvda, nvdaFeed) = _newStock("NVIDIA Stock Token", "NVDA", 180e8);
        (aapl, aaplFeed) = _newStock("Apple Stock Token", "AAPL", 260e8);
        (tsla, tslaFeed) = _newStock("Tesla Stock Token", "TSLA", 340e8);
        (spy, spyFeed) = _newStock("SPY ETF Token", "SPY", 620e8);
        (hood, hoodFeed) = _newStock("IndexHood Governance", "HOOD", 5e8);
    }

    /* ============ Helpers ============ */

    function _newStock(string memory name_, string memory symbol_, int256 price8)
        internal
        returns (MockStockToken token, MockAggregatorV3 feed)
    {
        token = new MockStockToken(name_, symbol_);
        feed = new MockAggregatorV3(8, price8);
        vm.prank(governance);
        config.addAllowedToken(address(token), address(feed));
    }

    function _deployCode(string memory artifactPath, bytes memory ctorArgs) internal returns (address addr) {
        bytes memory code = abi.encodePacked(vm.getCode(artifactPath), ctorArgs);
        assembly {
            addr := create(0, add(code, 0x20), mload(code))
        }
        require(addr != address(0), "deployCode failed");
    }

    /// @dev Create a simple 2-asset index (50/50 by construction units) as `creator`.
    function _createSimpleIndex(address creator) internal returns (address set) {
        address[] memory components = new address[](2);
        components[0] = address(nvda);
        components[1] = address(aapl);
        uint256[] memory units = new uint256[](2);
        units[0] = 1e18; // 1 NVDA per index token
        units[1] = 1e18; // 1 AAPL per index token
        vm.prank(creator);
        set = factory.createIndex(components, units, "Mag2 Index", "MAG2");
    }

    /// @dev Fund `user` with components and issue `quantity` of `set` to them.
    function _issue(address set, address user, uint256 quantity) internal {
        (address[] memory comps, uint256[] memory amounts) =
            IBasicIssuanceModule(basicIssuance).getRequiredComponentUnitsForIssue(set, quantity);
        for (uint256 i; i < comps.length; ++i) {
            MockStockToken(comps[i]).mint(user, amounts[i]);
            vm.prank(user);
            MockStockToken(comps[i]).approve(basicIssuance, amounts[i]);
        }
        vm.prank(user);
        IBasicIssuanceModule(basicIssuance).issue(set, quantity, user);
    }
}
