// script/UpgradeBox.s.sol
// SPDX-License-Identifier: MIT
pragma solidity ^0.8.31;

import "forge-std/Script.sol";
import {Upgrades} from "openzeppelin-foundry-upgrades/Upgrades.sol";

contract UpgradeBox is Script {
    function run() external {
        address proxy = vm.envAddress ("PROXY_ADDRESS");

        vm.startBroadcast();

    Upgrades.upgradeProxy(
        proxy,
        "BoxV2.sol:BoxV2",
        "" // no reinitializer call needed here
    );

    console.log("Upgraded to BoxV2");
    vm.stopBroadcast();

    }
}