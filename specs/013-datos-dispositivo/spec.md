# Especificación: Datos del dispositivo como Android (`poblar_datos_dispositivo`)

| Campo | Valor |
|---|---|
| Id | 013-datos-dispositivo |
| Rama | `013-datos-dispositivo` |
| Estado | Implementada (30/11/2026) |
| Origen | Código Android `poblar_datos_dispositivo` enviado al usuario para verificar la pestaña Dispositivo del Chequeo (30/11/2026) |

## Qué muestra la pestaña Dispositivo

Datos de `ConsultaOrdenes` opción 5 del dispositivo de la O/T elegida (ver
[contrato](contracts/datos-dispositivo.openapi.yaml)).

| Tipo | Campos |
|---|---|
| **001 (LoJack)** | Activación, Number Box (`serie`), Ubicación (editable). Sin Vid, Ip, Sim Card, Servidor, Firmware, Script ni APN |
| **002 (Rastreo)** | Serie, Unidad, Modelo, Vid, Ip, Sim Card, Ubicación, Servidor, Firmware, Script, APN. Aviso "Dispositivo no parametrizado" si `ip` o `simcard` = "0" |
| SIM (003) u otro | No consulta ni muestra datos (como Android) |

**Flujo (30/11/2026):** solo se elige la **Orden** (combo que empieza en "Seleccione" y lista solo
las O/T que traen dispositivo en la opción 2). Su **Dispositivo** se muestra, no se elige (decisión
del usuario: la O/T manda y el dispositivo debe ser coherente con ella). El tipo sale del
**prefijo** del dispositivo (LOJ 001, MON 002, SIM 003); con LOJ o MON se consulta la opción 5 y se
muestran sus campos. El switch **Datos Correctos** (Android `SwDispositivo`) exige
dispositivo y orden elegidos y la Ubicación escrita ("Debe ingresar la ubicación."), está bloqueado
si el dispositivo no está parametrizado y, sin ventana de confirmación (se quitó el 30/11: el
original no la tenía), deja el dispositivo, su estado y la Ubicación en esa O/T (van en su
Grabatrabajos) y bloquea la Ubicación; apagarlo quita la asignación. *Finalizar* exige el switch en cada O/T que trae
dispositivo en la opción 2 (antes exigía Datos Correctos en Ordenes, que se quitó).

**Combo Estado** (solo tipos 001 y 002): recorre las acciones de **todas** las O/T de la orden
(`ConsultaOrdenes` opción 2, en orden) y decide la **primera acción conocida**, como Android:

| Acción | Estado | Vid/Ip |
|---|---|---|
| 001 | Visible, bloqueado | — |
| 002 con `entregadirecta` = S | Visible, editable | — |
| 002 | Visible, bloqueado | — |
| 003 / 006 | Visible, editable | — |
| 011 (solo tipo 002) | Visible, bloqueado | Editables |
| Ninguna conocida | Oculto | — |

## Decisiones del usuario (30/11/2026)

- **Respuesta:** no va en Dispositivo (decisión final del usuario, 30/11). Se había vuelto a poner
  el mismo día al comparar con Android y se quitó otra vez.
- **Ubicación:** se queda como estaba: editable, solo números y obligatoria con dispositivo en
  **todos** los tipos (Android solo la edita en 001).
- **Varias O/T:** el Estado lo decide la primera acción conocida de todas las O/T, como Android
  (antes, con el chequeo por OS, se usaba la acción de la O/T elegida).
- Lo que Android hace y la app no puede copiar **no se implementa**: `control` = "R" (Estado
  bloqueado, Vid/Ip editables y combo de SIM `cmbdispoSIM`): el API no envía `control` ni la lista
  de SIM. El switch `SwDispositivo` **sí** se agregó (30/11) y se bloquea con "no parametrizado".

## Código

- `lib/screens/chequeo/chequeo_form_screen.dart` (`_tabDispositivo`, `_asignarDispositivo`): combos,
  campos por tipo y switch.
- `lib/state/chequeo_form_state.dart`: `elegirDispositivo`, `elegirOrdenDispositivo`,
  `faltaParaAsignar`, `asignarDispositivo`, `otsSinDispositivo`; `reglaDispositivo` con las acciones
  de todas las O/T. `ChequeoFormMapper.tipoPorPrefijo`.
- `lib/models/chequeo_detalle.dart` (`ReglaDispositivo.de`): la tabla de acciones.
- Pruebas: `test/chequeo_form_test.dart` y `test/chequeo_form_screen_test.dart`.

## Documentos relacionados

- [`contracts/datos-dispositivo.openapi.yaml`](contracts/datos-dispositivo.openapi.yaml)
- `tasks.md`: avance de esta spec.
- `../008-chequeo-formulario/spec.md`: formulario de Chequeo.
- `../../BITACORA.md`
