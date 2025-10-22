// SPDX-License-Identifier: MIT
pragma solidity 0.8.23;

import "forge-std/Script.sol";
import {console2} from "forge-std/console2.sol";

// From the MetaMask Delegation Framework
import {NonceEnforcer} from "delegation-framework/src/enforcers/NonceEnforcer.sol";

contract DeployNonceEnforcer is Script {
    function run() external {
        vm.startBroadcast();

        // NonceEnforcer is stateless; no constructor args
        NonceEnforcer enforcer = new NonceEnforcer();

        vm.stopBroadcast();
        console2.log("NonceEnforcer:", address(enforcer));
    }
}
