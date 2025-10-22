// SPDX-License-Identifier: MIT
pragma solidity ^0.8.24;

import {Script} from "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";
import {TipJar} from "../src/TipJar.sol";

contract DeployTipJar is Script {
    function run() external returns (TipJar deployed) {
        // Required
        address owner = vm.envAddress("OWNER"); // e.g. your EOA or ops multisig

        // Optional (defaults)
        address feeRecipient = vm.envOr("FEE_RECIPIENT", address(0));
        uint256 feeBpsU256 = vm.envOr("FEE_BPS", uint256(0)); // 0..10000
        require(feeBpsU256 <= 10_000, "FEE_BPS > 10000");
        uint16 feeBps = uint16(feeBpsU256);

        // Broadcast with the deployer key supplied via CLI flags or .env
        vm.startBroadcast();
        deployed = new TipJar(owner, feeRecipient, feeBps);
        vm.stopBroadcast();

        console2.log("TipJar deployed at:", address(deployed));
        console2.log("Owner:            ", owner);
        console2.log("Fee recipient:    ", feeRecipient);
        console2.log("Fee bps:          ", feeBps);
    }
}
