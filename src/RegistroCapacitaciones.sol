// SPDX-License-Identifier: MIT
pragma solidity 0.8.39;

/// @title RegistroCapacitaciones
/// @author Mauro Gómez
/// @notice Registro público de certificados de capacitaciones internas del SIU.
///         Cada certificado se identifica por la huella (hash SHA-256) de su PDF:
///         cualquier persona puede comprobar si un certificado es auténtico, si
///         sigue vigente y a qué capacitación corresponde, sin consultar al SIU.
/// @dev En la cadena solo se guardan hashes y metadatos mínimos. El PDF y los
///      datos personales del participante quedan fuera de la blockchain
///      (Ley 25.326 de Protección de Datos Personales).
contract RegistroCapacitaciones {
    // ------------------------------------------------------------------
    // Tipos
    // ------------------------------------------------------------------

    /// @notice Estados posibles de un certificado. Inexistente es el valor
    ///         por defecto que devuelve el mapping para un hash nunca registrado.
    enum EstadoCertificado {
        Inexistente,
        Vigente,
        Revocado
    }

    /// @notice Esto se refiera a capacitación interna como los cursos y talleres.
    struct Capacitacion {
        string nombre;
        uint16 cargaHoraria; // valor en horas
        bool activa; // se refiere a si admite nuevas emisiones
        uint32 certificadosEmitidos;
    }

    /// @notice Datos públicos de un certificado emitido.
    struct Certificado {
        uint256 capacitacionId;
        bytes32 titular; // hash del identificador de la persona con sal
        uint64 fechaEmision; // timestamp del bloque en que se registró
        address emisor; // cuenta que lo registró
        EstadoCertificado estado;
    }

    // ------------------------------------------------------------------
    // Estado
    // ------------------------------------------------------------------

    /// @notice Cuenta que desplegó el contrato y al ser admin gestiona quién puede emitir
    address public immutable administrador;

    /// @notice Cantidad de capacitaciones registradas incluyendo cerradas
    uint256 public totalCapacitaciones;

    /// @notice Cantidad total de certificados emitidos incluyendo los revocados
    uint256 public totalCertificados;

    /// @notice Cuentas habilitadas para registrar capacitaciones y emitir o revocar certificados.
    mapping(address => bool) public emisores;

    /// @notice Capacitaciones indexadas por ID.
    mapping(uint256 => Capacitacion) public capacitaciones;

    /// @notice Certificados indexados por el hash SHA-256 del PDF.
    mapping(bytes32 => Certificado) public certificados;

    // ------------------------------------------------------------------
    // Eventos
    // ------------------------------------------------------------------

    event EmisorActualizado(address indexed cuenta, bool habilitado);
    event CapacitacionRegistrada(uint256 indexed capacitacionId, string nombre, uint16 cargaHoraria);
    event CapacitacionCerrada(uint256 indexed capacitacionId);
    event CertificadoEmitido(
        bytes32 indexed hashCertificado, uint256 indexed capacitacionId, bytes32 indexed titular, address emisor
    );
    event CertificadoRevocado(bytes32 indexed hashCertificado, address indexed emisor, string motivo);

    // ------------------------------------------------------------------
    // Modifiers
    // ------------------------------------------------------------------

    modifier soloAdministrador() {
        require(msg.sender == administrador, "Registro: solo el administrador");
        _;
    }

    modifier soloEmisor() {
        require(emisores[msg.sender], "Registro: cuenta no habilitada para emitir");
        _;
    }

    modifier capacitacionActiva(uint256 capacitacionId) {
        require(capacitaciones[capacitacionId].activa, "Registro: capacitacion inexistente o cerrada");
        _;
    }

    modifier certificadoVigente(bytes32 hashCertificado) {
        require(
            certificados[hashCertificado].estado == EstadoCertificado.Vigente,
            "Registro: el certificado no esta vigente"
        );
        _;
    }

    // ------------------------------------------------------------------
    // Constructor
    // ------------------------------------------------------------------

    constructor() {
        administrador = msg.sender;
        emisores[msg.sender] = true;
        emit EmisorActualizado(msg.sender, true);
    }

    // ------------------------------------------------------------------
    // Gestión de emisores (rol administrador)
    // ------------------------------------------------------------------

    /// @notice Habilita una cuenta para emitir certificados, acá el area de capacitación debería gestionar.
    function agregarEmisor(address cuenta) external soloAdministrador {
        require(cuenta != address(0), "Registro: direccion invalida");
        require(!emisores[cuenta], "Registro: la cuenta ya es emisora");
        emisores[cuenta] = true;
        emit EmisorActualizado(cuenta, true);
    }

    /// @notice Quita el permiso de emisión a una cuenta, pero los certificados que ya se emitieron siguen siendo válidos.
    function quitarEmisor(address cuenta) external soloAdministrador {
        require(emisores[cuenta], "Registro: la cuenta no es emisora");
        emisores[cuenta] = false;
        emit EmisorActualizado(cuenta, false);
    }

    // ------------------------------------------------------------------
    // Catálogo de capacitaciones (rol emisor)
    // ------------------------------------------------------------------

    /// @notice Da de alta una capacitación y devuelve su ID.
    function registrarCapacitacion(string calldata nombre, uint16 cargaHoraria)
        external
        soloEmisor
        returns (uint256 capacitacionId)
    {
        require(bytes(nombre).length > 0, "Registro: nombre vacio");
        require(cargaHoraria > 0, "Registro: carga horaria invalida");

        capacitacionId = ++totalCapacitaciones;
        capacitaciones[capacitacionId] =
            Capacitacion({nombre: nombre, cargaHoraria: cargaHoraria, activa: true, certificadosEmitidos: 0});

        emit CapacitacionRegistrada(capacitacionId, nombre, cargaHoraria);
    }

    /// @notice Cierra una capacitación y no admite nuevas emisiones, pero sus certificados siguen verificables.
    function cerrarCapacitacion(uint256 capacitacionId) external soloEmisor capacitacionActiva(capacitacionId) {
        capacitaciones[capacitacionId].activa = false;
        emit CapacitacionCerrada(capacitacionId);
    }

    // ------------------------------------------------------------------
    // Certificados (rol emisor)
    // ------------------------------------------------------------------

    /// @notice Registra un certificado.
    /// @param hashCertificado SHA-256 del PDF del certificado.
    /// @param capacitacionId ID de una capacitación activa.
    /// @param titular Hash del identificador del participante (por ejemplo, CUIL o legajo) con una sal secreta.
    function emitirCertificado(bytes32 hashCertificado, uint256 capacitacionId, bytes32 titular)
        external
        soloEmisor
        capacitacionActiva(capacitacionId)
    {
        require(hashCertificado != bytes32(0), "Registro: hash vacio");
        require(titular != bytes32(0), "Registro: titular vacio");
        require(
            certificados[hashCertificado].estado == EstadoCertificado.Inexistente,
            "Registro: el certificado ya esta registrado"
        );

        certificados[hashCertificado] = Certificado({
            capacitacionId: capacitacionId,
            titular: titular,
            fechaEmision: uint64(block.timestamp),
            emisor: msg.sender,
            estado: EstadoCertificado.Vigente
        });
        capacitaciones[capacitacionId].certificadosEmitidos++;
        totalCertificados++;

        emit CertificadoEmitido(hashCertificado, capacitacionId, titular, msg.sender);
    }

    /// @notice Revoca un certificado vigente.
    ///         El registro no se borra pero queda como Revocado y el motivo queda en el evento.
    function revocarCertificado(bytes32 hashCertificado, string calldata motivo)
        external
        soloEmisor
        certificadoVigente(hashCertificado)
    {
        require(bytes(motivo).length > 0, "Registro: motivo vacio");
        certificados[hashCertificado].estado = EstadoCertificado.Revocado;
        emit CertificadoRevocado(hashCertificado, msg.sender, motivo);
    }

    // ------------------------------------------------------------------
    // Consultas
    // ------------------------------------------------------------------

    /// @notice Verifica un certificado a partir del hash de su PDF.
    /// @return valido true solo si el certificado existe y está vigente.
    /// @return estado Inexistente (0), Vigente (1) o Revocado (2).
    /// @return capacitacion Nombre de la capacitación.
    /// @return cargaHoraria Horas de la capacitación.
    /// @return fechaEmision Timestamp de emisión.
    function verificarCertificado(bytes32 hashCertificado)
        external
        view
        returns (
            bool valido,
            EstadoCertificado estado,
            string memory capacitacion,
            uint16 cargaHoraria,
            uint64 fechaEmision
        )
    {
        Certificado storage cert = certificados[hashCertificado];
        estado = cert.estado;
        valido = estado == EstadoCertificado.Vigente;
        if (estado != EstadoCertificado.Inexistente) {
            Capacitacion storage cap = capacitaciones[cert.capacitacionId];
            capacitacion = cap.nombre;
            cargaHoraria = cap.cargaHoraria;
            fechaEmision = cert.fechaEmision;
        }
    }

    /// @notice Confirma que un certificado vigente pertenece a una persona, sin revelar quién es.
    /// @param titular El mismo hash con sal que se usó al emitir (lo calcula el SIU o la propia persona).
    function perteneceA(bytes32 hashCertificado, bytes32 titular) external view returns (bool) {
        Certificado storage cert = certificados[hashCertificado];
        return cert.estado == EstadoCertificado.Vigente && cert.titular == titular;
    }
}
