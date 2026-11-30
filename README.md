# Registro de certificados de capacitaciones internas del SIU

Contrato inteligente en Solidity que registra en la blockchain la huella (hash SHA-256) de cada certificado de capacitación interna que emite el SIU. Con ese registro, cualquier persona puede comprobar si un PDF de certificado es auténtico, si sigue vigente y a qué capacitación corresponde, sin tener que consultar al SIU.

El contrato no publica datos personales: el titular de cada certificado se representa con un hash con sal.

## Resumen del despliegue

| Dato | Valor |
|---|---|
| Red | Ethereum Sepolia (chain ID 11155111) |
| Contrato | [0x458919252fAFB8F03b643E93F2cfA57d2C96f191](https://sepolia.etherscan.io/address/0x458919252fAFB8F03b643E93F2cfA57d2C96f191) |
| Código verificado | [Etherscan, pestaña Contract](https://sepolia.etherscan.io/address/0x458919252fAFB8F03b643E93F2cfA57d2C96f191#code) |
| Transacción de despliegue | [0x7ecec6c4…17816e](https://sepolia.etherscan.io/tx/0x7ecec6c4763bbaf286220753a20d9ed51f9f41f0e15e752accefe53eec17816e) |
| Cuenta que desplegó (administrador) | `0xfc47cde5d503eb2Ad1C9658700183CFDD91Fc763` |
| Pruebas en la red | `registrarCapacitacion` y `emitirCertificado` (ver [Interacción en Sepolia](#interacción-en-sepolia)) |

## Contenido

1. [Roles y permisos](#roles-y-permisos)
2. [Funciones principales](#funciones-principales)
3. [Cálculo de los hashes](#cálculo-de-los-hashes)
4. [Privacidad](#privacidad)
5. [Estructura del repositorio](#estructura-del-repositorio)
6. [Compilación y tests](#compilación-y-tests)
7. [Despliegue](#despliegue)
8. [Interacción en Sepolia](#interacción-en-sepolia)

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

`SAL_SECRETA` y el CUIL `20-12345678-9` son valores de ejemplo.

## Privacidad

En la cadena solo quedan hashes, IDs, nombres de capacitaciones y fechas. El PDF y los datos del participante permanecen en los sistemas del SIU, en línea con la Ley 25.326 de Protección de Datos Personales.

La protección del titular depende de que la sal sea secreta. Los CUIL tienen pocas combinaciones posibles, así que con la sal a la vista cualquiera podría probarlos todos hasta encontrar el hash. Por eso la sal real nunca debe publicarse ni subirse al repositorio.

## Estructura del repositorio

```
src/RegistroCapacitaciones.sol      contrato
test/RegistroCapacitaciones.t.sol   27 tests: unitarios, fuzzing e invariante
script/RegistroCapacitaciones.s.sol script de despliegue
broadcast/                          registro de los despliegues realizados
.github/workflows/test.yml          CI: formato, compilación y tests en cada push
.env.example                        plantilla de variables de entorno
```

## Compilación y tests

El proyecto usa Foundry. Estos son los comandos habituales:

```bash
forge build                 # compilar
forge test -vv              # correr los tests
forge coverage              # cobertura
```

## Despliegue

### Datos técnicos del despliegue en Sepolia

Además de lo que figura en el [resumen](#resumen-del-despliegue):

| Dato | Valor |
|---|---|
| Estado | Exitoso, bloque 12239842 |
| Compilador | solc 0.8.39, optimizador activado (200 runs) |
| Costo | 0.000773570875526999 ETH (8.251.421 gas a 0.093750019 gwei) |

El contrato se desplegó con el script de Foundry. Firmó la cuenta de MetaMask `0xfc47…c763`, importada en un keystore cifrado de Foundry, así que la clave privada nunca quedó escrita en texto plano. La salida del comando queda abajo como referencia, con el nombre del keystore reemplazado por `<keystore>`.

<details>
<summary>Salida del despliegue</summary>

```text
$ forge script script/RegistroCapacitaciones.s.sol:RegistroCapacitacionesScript --rpc-url $SEPOLIA_RPC_URL --account <keystore> --broadcast --skip-simulation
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

##### sepolia
✅  [Success] Hash: 0x7ecec6c4763bbaf286220753a20d9ed51f9f41f0e15e752accefe53eec17816e
Contract: RegistroCapacitaciones
Contract Address: 0x458919252fAFB8F03b643E93F2cfA57d2C96f191
Block: 12239842
Paid: 0.000773570875526999 ETH (8251421 gas * 0.093750019 gwei)

✅ Sequence #1 on sepolia | Total Paid: 0.000773570875526999 ETH (8251421 gas * avg 0.093750019 gwei)

==========================

ONCHAIN EXECUTION COMPLETE & SUCCESSFUL.

Deployed contracts (chain 11155111):
  RegistroCapacitaciones  0x458919252fAFB8F03b643E93F2cfA57d2C96f191

Transactions saved to: broadcast/RegistroCapacitaciones.s.sol/11155111/run-latest.json

Sensitive values saved to: cache/RegistroCapacitaciones.s.sol/11155111/run-latest.json
```

</details>

### Desplegar una nueva instancia

Antes de desplegar, copiá `.env.example` a `.env`, completá `SEPOLIA_RPC_URL` y `ETHERSCAN_API_KEY` y cargá las variables. El archivo `.env` está excluido en `.gitignore` y no debe subirse al repositorio.

```bash
cp .env.example .env
source .env
```

La cuenta que firma el despliegue queda como administradora del contrato. Hay dos formas de firmar.

Con una cuenta del keystore de Foundry, la opción usada en Sepolia. El comando pide la contraseña del keystore:

```bash
forge script script/RegistroCapacitaciones.s.sol:RegistroCapacitacionesScript \
  --rpc-url $SEPOLIA_RPC_URL --account <nombre_keystore> --broadcast \
  --verify --etherscan-api-key $ETHERSCAN_API_KEY
```

Con MetaMask. El comando abre una pestaña del navegador para aprobar la transacción:

```bash
forge create src/RegistroCapacitaciones.sol:RegistroCapacitaciones \
  --rpc-url $SEPOLIA_RPC_URL --browser --broadcast \
  --verify --etherscan-api-key $ETHERSCAN_API_KEY
```

## Interacción en Sepolia

Después del despliegue, el contrato se probó desde la pestaña Write Contract de Etherscan, conectada con la misma cuenta de MetaMask. Los resultados se consultaron desde Read Contract.

| Acción | Transacción | Bloque | Resultado |
|---|---|---|---|
| `registrarCapacitacion("SIU-Toba: desarrollo de operaciones", 24)` | [0xd8a48b66…fe0e82](https://sepolia.etherscan.io/tx/0xd8a48b660fdca151163fe13beadd076459f056a07dfc725f79643dd9c4fe0e82) | 12240234 | Evento `CapacitacionRegistrada`, capacitación ID 1 |
| `registrarCapacitacion("SIU-Toba: desarrollo de operaciones", 24)` | [0x0fdc0cd4…2fecaa4](https://sepolia.etherscan.io/tx/0x0fdc0cd441f3f47948633a9ac22fcea5b0f557d4eded3a4302eff2d5d2fecaa4) | 12240294 | Evento `CapacitacionRegistrada`, capacitación ID 2 |
| `emitirCertificado(hashCertificado, 1, titular)` | [0x64fb9cef…1327cd](https://sepolia.etherscan.io/tx/0x64fb9cef49988fd24cf4a7867e24c4c0f296ee89f41cac16c2a81b712b1327cd) | 12240349 | Evento `CertificadoEmitido` con emisor `0xfc47…c763` |

La segunda transacción repitió el registro de la misma capacitación, y el contrato la guardó con el ID 2. El certificado de prueba usa la capacitación con ID 1.

Valores usados para el certificado de prueba:

| Parámetro | Valor |
|---|---|
| `hashCertificado` | `0xb36e7a3772e724f6a26904ff5ccd61f5ac283eabac0f763d6c43c91393c69f0b` |
| `capacitacionId` | `1` |
| `titular` | `0xd630494005573108f66d83e9f1d109a488497af69bf0f3c08ad3f3230f7c2670` |

Los dos hashes se reproducen con estos comandos. El texto del certificado, la sal `SAL_DEMO` y el CUIL `20-00000000-0` son datos ficticios creados para la prueba.

```bash
echo 0x$(printf 'Certificado de prueba - Capacitacion SIU-Toba - 24 horas\n' | sha256sum | cut -d' ' -f1)
echo 0x$(printf '%s' 'SAL_DEMO|20-00000000-0' | sha256sum | cut -d' ' -f1)
```

La consulta `verificarCertificado(0xb36e7a37…c69f0b)` desde Read Contract devuelve:

```text
valido (bool) : true
estado (uint8) : 1
capacitacion (string) : SIU-Toba: desarrollo de operaciones
cargaHoraria (uint16) : 24
fechaEmision (uint64) : 1796001024
```

El estado `1` corresponde a Vigente. La misma consulta se puede hacer desde la terminal:

```bash
cast call 0x458919252fAFB8F03b643E93F2cfA57d2C96f191 \
  "verificarCertificado(bytes32)(bool,uint8,string,uint16,uint64)" \
  0xb36e7a3772e724f6a26904ff5ccd61f5ac283eabac0f763d6c43c91393c69f0b \
  --rpc-url $SEPOLIA_RPC_URL
```

### Cómo figuran las transacciones en Etherscan

La cuenta de MetaMask tenía activada la función de cuenta inteligente (EIP-7702). Por eso Etherscan muestra las tres transacciones con el método "Redeem Delegations", dirigidas al contrato de delegaciones de MetaMask (`0xdb9B1e94B5b69Df7e401DDbedE43491141047dB3`), que ejecuta la llamada en nombre de la cuenta.

La pestaña Logs de cada transacción muestra que la ejecución ocurrió en `RegistroCapacitaciones`. Además, `registrarCapacitacion` y `emitirCertificado` solo aceptan cuentas emisoras, y en el evento `CertificadoEmitido` el emisor es `0xfc47…c763`. Eso confirma que las llamadas salieron de la cuenta propia.
