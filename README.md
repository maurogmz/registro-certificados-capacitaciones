# Registro de certificados de capacitaciones internas del SIU

Contrato inteligente en Solidity que registra en la blockchain la huella (hash SHA-256) de cada certificado de capacitación interna que emite el SIU. Con ese registro, cualquier persona puede comprobar si un PDF de certificado es auténtico, si sigue vigente y a qué capacitación corresponde, sin tener que consultar al SIU.

El contrato no publica datos personales: el titular de cada certificado se representa con un hash con sal.

## Contenido

1. [Roles y permisos](#roles-y-permisos)
2. [Funciones principales](#funciones-principales)
3. [Cálculo de los hashes](#cálculo-de-los-hashes)
4. [Privacidad](#privacidad)
5. [Estructura del repositorio](#estructura-del-repositorio)
6. [Compilación y tests](#compilación-y-tests)
7. [Despliegue](#despliegue)

## Roles y permisos

| Rol | Permisos |
|---|---|
| Administrador (la cuenta que despliega el contrato) | Habilitar y quitar cuentas emisoras |
| Emisor (por ejemplo, el área de capacitación) | Registrar y cerrar capacitaciones, emitir y revocar certificados |
| Cualquier persona | Verificar un certificado por su hash y comprobar a quién pertenece |

## Funciones principales

| Función | Descripción |
|---|---|
| `registrarCapacitacion(nombre, cargaHoraria)` | Da de alta un curso y devuelve su ID. Los IDs empiezan en 1. |
| `emitirCertificado(hashCertificado, capacitacionId, titular)` | Registra el certificado en estado Vigente. |
| `revocarCertificado(hashCertificado, motivo)` | Pasa el certificado a estado Revocado. El motivo queda registrado en el evento. |
| `verificarCertificado(hashCertificado)` | Devuelve si es válido, su estado, la capacitación, la carga horaria y la fecha. Es una función `view`, por lo que consultarla no tiene costo. |
| `perteneceA(hashCertificado, titular)` | Confirma la titularidad sin revelar la identidad de la persona. |

## Cálculo de los hashes

El contrato trabaja con dos hashes. El del PDF es el que registra el emisor y el que calcula un tercero para verificar el certificado. El del titular combina el identificador de la persona con una sal secreta que guarda el SIU.

```bash
# Hash del PDF del certificado (lo que se registra y lo que verifica un tercero)
echo 0x$(sha256sum certificado.pdf | cut -d' ' -f1)

# Hash del titular: identificador de la persona con una sal secreta que guarda el SIU
echo 0x$(echo -n "SAL_SECRETA|20-12345678-9" | sha256sum | cut -d' ' -f1)
```

## Privacidad

En la cadena solo quedan hashes, IDs, nombres de capacitaciones y fechas. El PDF y los datos del participante permanecen en los sistemas del SIU, en línea con la Ley 25.326 de Protección de Datos Personales.

## Estructura del repositorio

```
src/RegistroCapacitaciones.sol      contrato
test/RegistroCapacitaciones.t.sol   27 tests: unitarios, fuzzing e invariante
script/RegistroCapacitaciones.s.sol script de despliegue
.github/workflows/test.yml          CI: formato, compilación y tests en cada push
```

## Compilación y tests

El proyecto usa Foundry. Estos son los comandos habituales:

```bash
forge build                 # compilar
forge test -vv              # correr los tests
forge coverage              # cobertura
```

## Despliegue

### Contrato desplegado en Sepolia

| Dato | Valor |
|---|---|
| Red | Ethereum Sepolia (chain ID 11155111) |
| Contrato | 0x458919252fAFB8F03b643E93F2cfA57d2C96f191 |
| Transacción de despliegue | 0x7ecec6c4763bbaf286220753a20d9ed51f9f41f0e15e752accefe53eec17816e |
| Código verificado | https://sepolia.etherscan.io/address/0x458919252fAFB8F03b643E93F2cfA57d2C96f191#code |
| Compilador | solc 0.8.39, optimizador activado (200 runs) |

```bash
$ forge script script/RegistroCapacitaciones.s.sol:RegistroCapacitacionesScript --rpc-url $SEPOLIA_RPC_URL --account mauro --broadcast --skip-simulation
Enter keystore password:
[⠊] Compiling...
[⠑] Compiling 18 files with Solc 0.8.39
[⠃] Solc 0.8.39 finished in 3.66s
Compiler run successful!
Script ran successfully.

== Return ==
registro: contract RegistroCapacitaciones 0x458919252fAFB8F03b643E93F2cfA57d2C96f191

== Logs ==
  RegistroCapacitaciones desplegado en: 0x458919252fAFB8F03b643E93F2cfA57d2C96f191
  Administrador: 0xfc47cde5d503eb2Ad1C9658700183CFDD91Fc763

SKIPPING ON CHAIN SIMULATION.
                                                                                                                                                                ##### sepolia                                                                                                                                                   ✅  [Success] Hash: 0x7ecec6c4763bbaf286220753a20d9ed51f9f41f0e15e752accefe53eec17816e                                                                          Contract: RegistroCapacitaciones                                                                                                                                Contract Address: 0x458919252fAFB8F03b643E93F2cfA57d2C96f191                                                                                                    Block: 12239842                                                                                                                                                 Paid: 0.000773570875526999 ETH (8251421 gas * 0.093750019 gwei)                                                                                                                                                                                                                                                                 
✅ Sequence #1 on sepolia | Total Paid: 0.000773570875526999 ETH (8251421 gas * avg 0.093750019 gwei)                                                                                                                                                                                                                           

==========================

ONCHAIN EXECUTION COMPLETE & SUCCESSFUL.

Deployed contracts (chain 11155111):
  RegistroCapacitaciones  0x458919252fAFB8F03b643E93F2cfA57d2C96f191

Transactions saved to: C:/Users/gomez/Desktop/Proyectos/registro-certificados-capacitaciones\broadcast\RegistroCapacitaciones.s.sol\11155111\run-latest.json

Sensitive values saved to: C:/Users/gomez/Desktop/Proyectos/registro-certificados-capacitaciones/cache\RegistroCapacitaciones.s.sol\11155111\run-latest.json
```

### Desplegar una nueva instancia

El despliegue se firma con MetaMask: el comando abre una pestaña del navegador para aprobar la transacción. Antes de ejecutarlo, copiá `.env.example` a `.env` y completá `SEPOLIA_RPC_URL` y `ETHERSCAN_API_KEY`.

```bash
cp .env.example .env        # completar SEPOLIA_RPC_URL y ETHERSCAN_API_KEY
source .env
forge create src/RegistroCapacitaciones.sol:RegistroCapacitaciones \
  --rpc-url $SEPOLIA_RPC_URL --browser --broadcast \
  --verify --etherscan-api-key $ETHERSCAN_API_KEY
```
