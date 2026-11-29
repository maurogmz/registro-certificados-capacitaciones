// SPDX-License-Identifier: MIT
pragma solidity 0.8.39;

import {Script, console} from "forge-std/Script.sol";
import {RegistroCapacitaciones} from "../src/RegistroCapacitaciones.sol";

/// Despliega RegistroCapacitaciones. La cuenta que firma queda como administradora y emisora.
/// Uso local:   forge script script/RegistroCapacitaciones.s.sol --rpc-url http://127.0.0.1:8545 --private-key <clave de anvil> --broadcast
/// Uso Sepolia: forge script script/RegistroCapacitaciones.s.sol --rpc-url sepolia --account <keystore> --broadcast --verify
contract RegistroCapacitacionesScript is Script {
    function run() external returns (RegistroCapacitaciones registro) {
        vm.startBroadcast();
        registro = new RegistroCapacitaciones();
        vm.stopBroadcast();

        console.log("RegistroCapacitaciones desplegado en:", address(registro));
        console.log("Administrador:", registro.administrador());
    }
}
