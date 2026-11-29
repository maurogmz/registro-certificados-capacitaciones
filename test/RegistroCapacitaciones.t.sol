// SPDX-License-Identifier: MIT
pragma solidity 0.8.39;

import {Test} from "forge-std/Test.sol";
import {RegistroCapacitaciones} from "../src/RegistroCapacitaciones.sol";
import {RegistroCapacitacionesScript} from "../script/RegistroCapacitaciones.s.sol";

/// Tests unitarios y de fuzzing. setUp deja una capacitación activa con ID 1
/// y una cuenta emisora además del administrador.
contract RegistroCapacitacionesTest is Test {
    RegistroCapacitaciones internal registro;

    address internal admin = makeAddr("admin");
    address internal areaCapacitacion = makeAddr("areaCapacitacion");
    address internal intruso = makeAddr("intruso");

    // sha256 es un precompilado: se calcula una vez en setUp para que no interfiera con vm.expectRevert
    bytes32 internal HASH_PDF;
    bytes32 internal constant TITULAR = keccak256("sal-secreta|20-12345678-9");
    uint256 internal capId;

    event EmisorActualizado(address indexed cuenta, bool habilitado);
    event CapacitacionRegistrada(uint256 indexed capacitacionId, string nombre, uint16 cargaHoraria);
    event CertificadoEmitido(
        bytes32 indexed hashCertificado, uint256 indexed capacitacionId, bytes32 indexed titular, address emisor
    );
    event CertificadoRevocado(bytes32 indexed hashCertificado, address indexed emisor, string motivo);

    function setUp() public {
        HASH_PDF = sha256("certificado-mauro-g-toba-2026.pdf");

        vm.prank(admin);
        registro = new RegistroCapacitaciones();

        vm.prank(admin);
        registro.agregarEmisor(areaCapacitacion);

        vm.prank(areaCapacitacion);
        capId = registro.registrarCapacitacion("SIU-Toba: desarrollo de operaciones", 24);
    }

    function _emitir(bytes32 hashPdf) internal {
        vm.prank(areaCapacitacion);
        registro.emitirCertificado(hashPdf, capId, TITULAR);
    }

    // ------------------------------------------------------------ constructor

    function test_Constructor_AdministradorEsEmisor() public view {
        assertEq(registro.administrador(), admin);
        assertTrue(registro.emisores(admin));
        assertEq(registro.totalCertificados(), 0);
    }

    // ------------------------------------------------------------ emisores

    function test_AgregarEmisor_HabilitaYEmiteEvento() public {
        address nuevo = makeAddr("nuevo");
        vm.expectEmit(true, false, false, true, address(registro));
        emit EmisorActualizado(nuevo, true);

        vm.prank(admin);
        registro.agregarEmisor(nuevo);
        assertTrue(registro.emisores(nuevo));
    }

    function test_RevertWhen_NoAdministradorAgregaEmisor() public {
        vm.expectRevert(bytes("Registro: solo el administrador"));
        vm.prank(intruso);
        registro.agregarEmisor(intruso);
    }

    function test_RevertWhen_AgregaDireccionCero() public {
        vm.expectRevert(bytes("Registro: direccion invalida"));
        vm.prank(admin);
        registro.agregarEmisor(address(0));
    }

    function test_EmisorQuitadoNoPuedeEmitir() public {
        vm.prank(admin);
        registro.quitarEmisor(areaCapacitacion);

        vm.expectRevert(bytes("Registro: cuenta no habilitada para emitir"));
        _emitir(HASH_PDF);
    }

    function test_CertificadosPreviosSiguenValidosAlQuitarEmisor() public {
        _emitir(HASH_PDF);
        vm.prank(admin);
        registro.quitarEmisor(areaCapacitacion);

        (bool valido,,,,) = registro.verificarCertificado(HASH_PDF);
        assertTrue(valido);
    }

    // ------------------------------------------------------------ capacitaciones

    function test_RegistrarCapacitacion_GuardaDatos() public view {
        (string memory nombre, uint16 horas, bool activa, uint32 emitidos) = registro.capacitaciones(capId);
        assertEq(capId, 1);
        assertEq(nombre, "SIU-Toba: desarrollo de operaciones");
        assertEq(horas, 24);
        assertTrue(activa);
        assertEq(emitidos, 0);
    }

    function test_RegistrarCapacitacion_EmiteEvento() public {
        vm.expectEmit(true, false, false, true, address(registro));
        emit CapacitacionRegistrada(2, "SIU-Guarani: gestion de actas", 8);

        vm.prank(areaCapacitacion);
        registro.registrarCapacitacion("SIU-Guarani: gestion de actas", 8);
    }

    function test_RevertWhen_NoEmisorRegistraCapacitacion() public {
        vm.expectRevert(bytes("Registro: cuenta no habilitada para emitir"));
        vm.prank(intruso);
        registro.registrarCapacitacion("Falsa", 10);
    }

    function test_RevertWhen_CapacitacionSinNombreOSinHoras() public {
        vm.startPrank(areaCapacitacion);
        vm.expectRevert(bytes("Registro: nombre vacio"));
        registro.registrarCapacitacion("", 10);
        vm.expectRevert(bytes("Registro: carga horaria invalida"));
        registro.registrarCapacitacion("Curso", 0);
        vm.stopPrank();
    }

    function test_RevertWhen_EmiteEnCapacitacionCerrada() public {
        vm.prank(areaCapacitacion);
        registro.cerrarCapacitacion(capId);

        vm.expectRevert(bytes("Registro: capacitacion inexistente o cerrada"));
        _emitir(HASH_PDF);
    }

    // ------------------------------------------------------------ emisión

    function test_Emitir_CaminoFeliz() public {
        _emitir(HASH_PDF);

        (bool valido, RegistroCapacitaciones.EstadoCertificado estado, string memory cap, uint16 horas, uint64 fecha) =
            registro.verificarCertificado(HASH_PDF);
        assertTrue(valido);
        assertEq(uint256(estado), uint256(RegistroCapacitaciones.EstadoCertificado.Vigente));
        assertEq(cap, "SIU-Toba: desarrollo de operaciones");
        assertEq(horas, 24);
        assertEq(fecha, block.timestamp);
        assertEq(registro.totalCertificados(), 1);
        (,,, uint32 emitidos) = registro.capacitaciones(capId);
        assertEq(emitidos, 1);
    }

    function test_Emitir_EmiteEvento() public {
        vm.expectEmit(true, true, true, true, address(registro));
        emit CertificadoEmitido(HASH_PDF, capId, TITULAR, areaCapacitacion);
        _emitir(HASH_PDF);
    }

    function test_RevertWhen_EmiteDosVecesElMismoHash() public {
        _emitir(HASH_PDF);
        vm.expectRevert(bytes("Registro: el certificado ya esta registrado"));
        _emitir(HASH_PDF);
    }

    function test_RevertWhen_NoEmisorEmite() public {
        vm.expectRevert(bytes("Registro: cuenta no habilitada para emitir"));
        vm.prank(intruso);
        registro.emitirCertificado(HASH_PDF, capId, TITULAR);
    }

    function test_RevertWhen_CapacitacionInexistente() public {
        vm.expectRevert(bytes("Registro: capacitacion inexistente o cerrada"));
        vm.prank(areaCapacitacion);
        registro.emitirCertificado(HASH_PDF, 99, TITULAR);
    }

    function test_RevertWhen_HashOTitularVacios() public {
        vm.startPrank(areaCapacitacion);
        vm.expectRevert(bytes("Registro: hash vacio"));
        registro.emitirCertificado(bytes32(0), capId, TITULAR);
        vm.expectRevert(bytes("Registro: titular vacio"));
        registro.emitirCertificado(HASH_PDF, capId, bytes32(0));
        vm.stopPrank();
    }

    // ------------------------------------------------------------ revocación

    function test_Revocar_CambiaEstadoYEmiteEvento() public {
        _emitir(HASH_PDF);

        vm.expectEmit(true, true, false, true, address(registro));
        emit CertificadoRevocado(HASH_PDF, areaCapacitacion, "Error en la carga horaria");
        vm.prank(areaCapacitacion);
        registro.revocarCertificado(HASH_PDF, "Error en la carga horaria");

        (bool valido, RegistroCapacitaciones.EstadoCertificado estado,,,) = registro.verificarCertificado(HASH_PDF);
        assertFalse(valido);
        assertEq(uint256(estado), uint256(RegistroCapacitaciones.EstadoCertificado.Revocado));
        assertFalse(registro.perteneceA(HASH_PDF, TITULAR));
    }

    function test_RevertWhen_RevocaInexistenteODosVeces() public {
        vm.expectRevert(bytes("Registro: el certificado no esta vigente"));
        vm.prank(areaCapacitacion);
        registro.revocarCertificado(HASH_PDF, "motivo");

        _emitir(HASH_PDF);
        vm.startPrank(areaCapacitacion);
        registro.revocarCertificado(HASH_PDF, "motivo");
        vm.expectRevert(bytes("Registro: el certificado no esta vigente"));
        registro.revocarCertificado(HASH_PDF, "motivo");
        vm.stopPrank();
    }

    function test_RevertWhen_RevocaSinMotivo() public {
        _emitir(HASH_PDF);
        vm.expectRevert(bytes("Registro: motivo vacio"));
        vm.prank(areaCapacitacion);
        registro.revocarCertificado(HASH_PDF, "");
    }

    function test_RevertWhen_NoEmisorRevoca() public {
        _emitir(HASH_PDF);
        vm.expectRevert(bytes("Registro: cuenta no habilitada para emitir"));
        vm.prank(intruso);
        registro.revocarCertificado(HASH_PDF, "intento malicioso");
    }

    // ------------------------------------------------------------ consultas

    function test_Verificar_HashDesconocidoEsInvalido() public view {
        (bool valido, RegistroCapacitaciones.EstadoCertificado estado, string memory cap,, uint64 fecha) =
            registro.verificarCertificado(sha256("pdf-adulterado"));
        assertFalse(valido);
        assertEq(uint256(estado), uint256(RegistroCapacitaciones.EstadoCertificado.Inexistente));
        assertEq(bytes(cap).length, 0);
        assertEq(fecha, 0);
    }

    function test_PerteneceA_DistingueTitular() public {
        _emitir(HASH_PDF);
        assertTrue(registro.perteneceA(HASH_PDF, TITULAR));
        assertFalse(registro.perteneceA(HASH_PDF, keccak256("otra-persona")));
    }

    // ------------------------------------------------------------ fuzzing

    function testFuzz_CualquierHashEmitidoSeVerifica(bytes32 hashPdf) public {
        vm.assume(hashPdf != bytes32(0));
        _emitir(hashPdf);
        (bool valido,,,,) = registro.verificarCertificado(hashPdf);
        assertTrue(valido);
    }

    function testFuzz_NingunaCuentaAjenaPuedeEmitir(address cuenta) public {
        vm.assume(cuenta != admin && cuenta != areaCapacitacion);
        vm.expectRevert(bytes("Registro: cuenta no habilitada para emitir"));
        vm.prank(cuenta);
        registro.emitirCertificado(HASH_PDF, capId, TITULAR);
    }

    // ------------------------------------------------------------ script

    function test_Script_DespliegaElContrato() public {
        RegistroCapacitacionesScript script = new RegistroCapacitacionesScript();
        RegistroCapacitaciones desplegado = script.run();
        assertTrue(desplegado.emisores(desplegado.administrador()));
        assertEq(desplegado.totalCapacitaciones(), 0);
    }
}

/// Handler para el test de invariantes: única puerta del fuzzer al contrato.
contract RegistroHandler is Test {
    RegistroCapacitaciones public registro;
    uint256 public emitidosFantasma;
    uint256 public constant MAX_CAPACITACIONES = 5;

    constructor(RegistroCapacitaciones _registro) {
        registro = _registro;
    }

    function registrarCapacitacion(uint16 horas) external {
        if (registro.totalCapacitaciones() >= MAX_CAPACITACIONES) return;
        horas = uint16(bound(horas, 1, 500));
        registro.registrarCapacitacion("Curso", horas);
    }

    function emitir(bytes32 hashPdf, uint256 semillaCap) external {
        uint256 total = registro.totalCapacitaciones();
        if (total == 0 || hashPdf == bytes32(0)) return;
        uint256 id = bound(semillaCap, 1, total);
        (,, bool activa,) = registro.capacitaciones(id);
        (, RegistroCapacitaciones.EstadoCertificado estado,,,) = registro.verificarCertificado(hashPdf);
        if (!activa || estado != RegistroCapacitaciones.EstadoCertificado.Inexistente) return;
        registro.emitirCertificado(hashPdf, id, keccak256(abi.encode(hashPdf)));
        emitidosFantasma++;
    }

    function revocar(bytes32 hashPdf) external {
        (bool valido,,,,) = registro.verificarCertificado(hashPdf);
        if (!valido) return;
        registro.revocarCertificado(hashPdf, "test");
    }

    function cerrar(uint256 semillaCap) external {
        uint256 total = registro.totalCapacitaciones();
        if (total == 0) return;
        uint256 id = bound(semillaCap, 1, total);
        (,, bool activa,) = registro.capacitaciones(id);
        if (activa) registro.cerrarCapacitacion(id);
    }
}

contract RegistroCapacitacionesInvariantTest is Test {
    RegistroCapacitaciones internal registro;
    RegistroHandler internal handler;

    function setUp() public {
        registro = new RegistroCapacitaciones(); // este contrato de test es el administrador
        handler = new RegistroHandler(registro);
        registro.agregarEmisor(address(handler));
        targetContract(address(handler));
    }

    /// El total global coincide con la suma de los contadores por capacitación
    /// y con lo que el handler efectivamente emitió.
    function invariant_TotalesConsistentes() public view {
        uint256 suma;
        for (uint256 id = 1; id <= registro.totalCapacitaciones(); id++) {
            (,,, uint32 emitidos) = registro.capacitaciones(id);
            suma += emitidos;
        }
        assertEq(suma, registro.totalCertificados());
        assertEq(registro.totalCertificados(), handler.emitidosFantasma());
    }
}
