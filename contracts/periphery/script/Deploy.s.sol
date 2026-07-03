// SPDX-License-Identifier: Apache-2.0
pragma solidity ^0.8.21;

import {Script, console2} from "forge-std/Script.sol";
import {stdJson} from "forge-std/StdJson.sol";
import {HoodConfig} from "../src/HoodConfig.sol";
import {HoodTreasury} from "../src/HoodTreasury.sol";
import {HoodIndexManager} from "../src/HoodIndexManager.sol";
import {IndexHoodFactory} from "../src/IndexHoodFactory.sol";
import {IndexNAVLens} from "../src/IndexNAVLens.sol";
import {
    IGatedSetTokenCreator,
    IBasicIssuanceModule,
    IStreamingFeeModule
} from "../src/interfaces/IExternal.sol";

interface IControllerAdmin {
    function initialize(address[] memory, address[] memory, address[] memory, uint256[] memory) external;
    function renounceOwnership() external;
    function isSet(address) external view returns (bool);
}

interface IGatedCreatorAdmin {
    function setFactory(address) external;
    function factory() external view returns (address);
}

/**
 * Full-system deployment for Robinhood Chain.
 *
 * Usage:
 *   cd contracts/core && forge build                # core artifacts first
 *   cd ../periphery && forge build
 *   forge script script/Deploy.s.sol \
 *     --rpc-url "$RPC_URL" --private-key "$PRIVATE_KEY" --broadcast --slow
 *
 * Reads script/config/robinhood-mainnet.json:
 *   - governance: address receiving ownership of config + treasury
 *   - initialStreamingFeeWad
 *   - tokens[]: {symbol, token, feed} — entries with feed == 0x0 are skipped
 *     (allowlist them later via HoodConfig.addAllowedToken).
 *
 * Controller ownership is RENOUNCED at the end (set RENOUNCE_CONTROLLER=false
 * env var to keep it during dress rehearsals).
 */
contract Deploy is Script {
    using stdJson for string;

    string internal constant CORE = "../core/out/";

    function run() external {
        string memory cfg = vm.readFile("script/config/robinhood-mainnet.json");
        address governance = cfg.readAddress(".governance");
        uint256 initialFeeWad = vm.parseUint(cfg.readString(".initialStreamingFeeWad"));
        bool renounce = vm.envOr("RENOUNCE_CONTROLLER", true);

        vm.startBroadcast();

        // 1. Treasury (owned by deployer until governance handoff below)
        HoodTreasury treasury = new HoodTreasury(msg.sender);

        // 2. Governance config
        HoodConfig config = new HoodConfig(msg.sender, address(treasury), initialFeeWad);

        // 3. Audited core (0.6.10 artifacts, unmodified)
        address controller = _deployCore("Controller.sol/Controller.json", abi.encode(address(treasury)));
        address bim = _deployCore("BasicIssuanceModule.sol/BasicIssuanceModule.json", abi.encode(controller));
        address sfm = _deployCore("StreamingFeeModule.sol/StreamingFeeModule.json", abi.encode(controller));
        address creator = _deployCore("GatedSetTokenCreator.sol/GatedSetTokenCreator.json", abi.encode(controller));

        // 4. Periphery wiring
        IndexHoodFactory factory =
            new IndexHoodFactory(config, IGatedSetTokenCreator(creator), bim, sfm);
        HoodIndexManager manager = new HoodIndexManager(
            address(factory), config, IBasicIssuanceModule(bim), IStreamingFeeModule(sfm)
        );
        factory.setManager(address(manager));
        IGatedCreatorAdmin(creator).setFactory(address(factory));
        IndexNAVLens lens = new IndexNAVLens(config);

        // 5. Controller: our gated creator is the ONLY factory, then burn ownership
        {
            address[] memory factories = new address[](1);
            factories[0] = creator;
            address[] memory modules = new address[](2);
            modules[0] = bim;
            modules[1] = sfm;
            IControllerAdmin(controller).initialize(
                factories, modules, new address[](0), new uint256[](0)
            );
            if (renounce) IControllerAdmin(controller).renounceOwnership();
        }

        // 6. Allowlist every token with a configured feed
        uint256 nTokens = _allowlistTokens(cfg, config);

        // 7. Governance handoff (two-step: governance must acceptOwnership)
        config.transferOwnership(governance);
        treasury.transferOwnership(governance);

        vm.stopBroadcast();

        // 8. Report
        console2.log("== IndexHood deployment ==");
        console2.log("Controller:          ", controller);
        console2.log("BasicIssuanceModule: ", bim);
        console2.log("StreamingFeeModule:  ", sfm);
        console2.log("GatedSetTokenCreator:", creator);
        console2.log("HoodTreasury:        ", address(treasury));
        console2.log("HoodConfig:          ", address(config));
        console2.log("IndexHoodFactory:    ", address(factory));
        console2.log("HoodIndexManager:    ", address(manager));
        console2.log("IndexNAVLens:        ", address(lens));
        console2.log("Allowlisted tokens:  ", nTokens);
        console2.log("Controller renounced:", renounce);

        _writeDeploymentsFile(
            controller, bim, sfm, creator, address(treasury), address(config),
            address(factory), address(manager), address(lens)
        );
    }

    function _allowlistTokens(string memory cfg, HoodConfig config) internal returns (uint256 count) {
        address[] memory tokens = cfg.readAddressArray(".tokens");
        address[] memory feeds = cfg.readAddressArray(".feeds");
        require(tokens.length == feeds.length, "config: tokens/feeds length mismatch");
        for (uint256 i; i < tokens.length; ++i) {
            if (feeds[i] != address(0)) {
                config.addAllowedToken(tokens[i], feeds[i]);
                ++count;
            }
        }
    }

    function _deployCore(string memory artifact, bytes memory args) internal returns (address addr) {
        bytes memory code = abi.encodePacked(vm.getCode(string.concat(CORE, artifact)), args);
        assembly {
            addr := create(0, add(code, 0x20), mload(code))
        }
        require(addr != address(0), "core deploy failed");
    }

    function _writeDeploymentsFile(
        address controller, address bim, address sfm, address creator, address treasury,
        address config, address factory, address manager, address lens
    ) internal {
        string memory o = "deployment";
        o.serialize("controller", controller);
        o.serialize("basicIssuanceModule", bim);
        o.serialize("streamingFeeModule", sfm);
        o.serialize("gatedSetTokenCreator", creator);
        o.serialize("hoodTreasury", treasury);
        o.serialize("hoodConfig", config);
        o.serialize("indexHoodFactory", factory);
        o.serialize("hoodIndexManager", manager);
        string memory out = o.serialize("indexNAVLens", lens);
        vm.writeJson(out, "./deployments/robinhood-mainnet.json");
    }
}
