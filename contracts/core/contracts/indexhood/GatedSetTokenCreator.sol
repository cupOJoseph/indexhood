/*
    IndexHood addition — NOT part of the audited upstream vendored core.

    GatedSetTokenCreator is a line-for-line fork of Set Protocol's
    SetTokenCreator (see ../protocol/SetTokenCreator.sol) with exactly one
    behavioral change: create() may only be called by the IndexHoodFactory,
    which enforces the stock-token allowlist and governance-token policy
    before any SetToken is deployed and registered with the Controller.

    Because this contract is the ONLY factory registered with the Controller,
    every SetToken in the system provably passed IndexHoodFactory validation.

    Licensed under the Apache License, Version 2.0 (the "License");
    you may not use this file except in compliance with the License.
    You may obtain a copy of the License at

    http://www.apache.org/licenses/LICENSE-2.0

    SPDX-License-Identifier: Apache License, Version 2.0
*/

pragma solidity 0.6.10;
pragma experimental "ABIEncoderV2";

import { IController } from "../interfaces/IController.sol";
import { SetToken } from "../protocol/SetToken.sol";
import { AddressArrayUtils } from "../lib/AddressArrayUtils.sol";

/**
 * @title GatedSetTokenCreator
 * @author IndexHood (forked from Set Protocol's SetTokenCreator)
 *
 * Deploys new SetToken contracts and registers them with the Controller.
 * Unlike the upstream SetTokenCreator, creation is gated to the
 * IndexHoodFactory (set once by the deployer during system wiring).
 */
contract GatedSetTokenCreator {
    using AddressArrayUtils for address[];

    /* ============ Events ============ */

    event SetTokenCreated(address indexed _setToken, address _manager, string _name, string _symbol);
    event FactorySet(address _factory);

    /* ============ State Variables ============ */

    // Instance of the controller smart contract
    IController public controller;
    // Address that deployed this contract; may set the factory exactly once
    address public deployer;
    // The IndexHoodFactory — sole address allowed to call create()
    address public factory;

    /* ============ Functions ============ */

    /**
     * @param _controller          Instance of the controller
     */
    constructor(IController _controller) public {
        controller = _controller;
        deployer = msg.sender;
    }

    /**
     * One-shot wiring of the IndexHoodFactory. Only the deployer may call,
     * and only while the factory is unset.
     */
    function setFactory(address _factory) external {
        require(msg.sender == deployer, "Only deployer");
        require(factory == address(0), "Factory already set");
        require(_factory != address(0), "Factory must not be null address");
        factory = _factory;
        emit FactorySet(_factory);
    }

    /**
     * ONLY INDEXHOOD FACTORY. Creates a SetToken smart contract and registers it
     * with the controller. Positions are instantiated as DEFAULT (positionState = 0).
     *
     * @param _components             List of addresses of components for initial Positions
     * @param _units                  List of units. Each unit is the # of components per 10^18 of a SetToken
     * @param _modules                List of modules to enable. All modules must be approved by the Controller
     * @param _manager                Address of the manager
     * @param _name                   Name of the SetToken
     * @param _symbol                 Symbol of the SetToken
     * @return address                Address of the newly created SetToken
     */
    function create(
        address[] memory _components,
        int256[] memory _units,
        address[] memory _modules,
        address _manager,
        string memory _name,
        string memory _symbol
    )
        external
        returns (address)
    {
        require(msg.sender == factory, "Only IndexHood factory");
        require(_components.length > 0, "Must have at least 1 component");
        require(_components.length == _units.length, "Component and unit lengths must be the same");
        require(!_components.hasDuplicate(), "Components must not have a duplicate");
        require(_modules.length > 0, "Must have at least 1 module");
        require(_manager != address(0), "Manager must not be empty");

        for (uint256 i = 0; i < _components.length; i++) {
            require(_components[i] != address(0), "Component must not be null address");
            require(_units[i] > 0, "Units must be greater than 0");
        }

        for (uint256 j = 0; j < _modules.length; j++) {
            require(controller.isModule(_modules[j]), "Must be enabled module");
        }

        // Creates a new SetToken instance
        SetToken setToken = new SetToken(
            _components,
            _units,
            _modules,
            controller,
            _manager,
            _name,
            _symbol
        );

        // Registers Set with controller
        controller.addSet(address(setToken));

        emit SetTokenCreated(address(setToken), _manager, _name, _symbol);

        return address(setToken);
    }
}
