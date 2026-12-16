// SPDX-License-Identifier: MIT
pragma solidity ^0.8.31;

import "forge-std/Script.sol";
import {Upgrades} from "openzeppelin-foundry-upgrades/Upgrades.sol";
import {BoxV1} from "../src/BoxV1.sol";

contract DeployBox is Script {
    function run() external {
        vm.startBroadcast();

        address proxy = Upgrades.deployUUPSProxy(
            "BoxV1.sol:BoxV1",
            abi.encodeCall(BoxV1.initialize, (42))
        );

        console.log("Proxy deployed at:", proxy);

        vm.stopBroadcast();
    }
}