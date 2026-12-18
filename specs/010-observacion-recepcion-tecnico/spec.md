# Especificación: Guardar la observación en la pantalla del acta (RecepcionDocumentoTecnico)

| Campo | Valor |
|---|---|
| Id | 010-observacion-recepcion-tecnico |
| Rama | `main` |
| Estado | ✅ Funcionando en Desa (06/11/2026) |
| Depende de | [009](../009-recepcion-tecnico-pdf/spec.md) (pantalla Recepción de Taller con el acta) |
| Versión | 1 (06/11/2026) |

## Contexto

En **Chequeo › Recepción de Taller** (pantalla del acta en PDF, spec 009) el técnico marca Con/Sin
Novedad, escribe una observación en el campo **Recepción** y pulsa **Grabar**. Código Android
compartido por el usuario (06/11/2026):

```java
// método RecepcionDocumentoTecnico
String opcion = "7";
resDocumento = ws.ConsultarRecepcionTecnico(
    usuario,
    datClienteIdnetsuite,  // id de Netsuite
    datOrdenIdNetsuite,    // id de Netsuite
    opcion,
    datCliente,            // cédula del cliente
    datTaller,
    txtcomentario);        // el comentario u observación que pone en la pantalla
```

Desde la spec 008 la app ya enviaba `POST /RecepcionDocumentoTecnico`, pero con los **41 campos** del
`GuardarRecepcionDTO` (34 vacíos) y respondía **HTTP 500 sin cuerpo en 0,1–0,3 s** (7 intentos, 05 y
06/11/2026), siempre con `comentario` vacío.

## Cuerpo (`GuardarRecepcionDTO`, solo los campos de Android)

| Campo | Valor | Origen |
|---|---|---|
| `usuario` | `usuarioId` (1617) | Sesión |
| `clienteNet` | `idCliente` (921786) | Fila de ConsultaData (id de Netsuite) |
| `ordenNet` | `idOrdenServicio` (3465226) | Fila de ConsultaData (id de Netsuite) |
| `opcion` | `7` | Fijo |
| `cliente` | cédula/RUC (`identificacion`) | Fila de ConsultaData |
| `taller` | `idTaller` | Fila de ConsultaData |
| `comentario` | Texto del campo **Recepción** | Pantalla |
| `subsidiaria` | `2` | Sesión |
| `vehiculo` | `idVehiculo` (1046750) | Fila de ConsultaData — confirmado por el usuario |
| `orden` | OS **con prefijo** (`OS1025141924`) | Fila de ConsultaData — confirmado por el usuario |

Los demás campos del DTO **no se envían** (antes iban como texto vacío).

Contrato: [`contracts/observacion-recepcion-tecnico.openapi.yaml`](contracts/observacion-recepcion-tecnico.openapi.yaml).

## Historias de usuario

### HU-1 — Guardar la observación (P1)

1. *Grabar* exige Con/Sin Novedad y **una observación** (no vacía).
2. Muestra el JSON ("JSON a enviar") y solo envía con *Enviar*.
3. Muestra la respuesta del servidor; desde ahí se sigue al formulario de chequeo.

## Requisitos funcionales

| Id | Requisito |
|---|---|
| FR-001 | El cuerpo lleva solo los 10 campos de la tabla. |
| FR-002 | Sin observación no se envía: aviso "Escribe la observación". |
| FR-003 | `comentario` = texto del campo Recepción, sin espacios al inicio ni al final. |

## Preguntas abiertas

1. ✅ Resuelta (06/11/2026): `usuario` = **usuarioId** (1617), según el JSON del usuario.
2. [NEEDS CLARIFICATION] Con/Sin Novedad: ¿se envía en algún campo? Android no lo pasa.

## Criterios de éxito

- SC-001: *Grabar* con observación en una O/T recepcionada (p. ej. OT0000172581) responde 200.
- SC-002: `flutter test --exclude-tags live` en verde.
