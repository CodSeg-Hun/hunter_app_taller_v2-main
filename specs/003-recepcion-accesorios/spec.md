# Especificación: Novedad Comercial desde la OS y Accesorios desde ApiTaller

| Campo | Valor |
|---|---|
| Id | 003-recepcion-accesorios |
| Rama | `logs-dispositivo` (no se integra a `main` hasta aprobar) |
| Estado | Hecho — revisado por el usuario en Chrome (20/10/2026) |
| Depende de | [002-recepcion-api](../002-recepcion-api/spec.md) (sesión global, `ApiTaller`, `ConsultaRecepcion`) |
| Versión | 1 (20/10/2026) |

## Contexto

En el detalle de la recepción (`Recepción · OS…`), revisado por el usuario en Chrome:

- **Datos Vehículos → Trabajos:** *Novedad Comercial* es una lista fija (Ninguna, Cambio de titular,
  Garantía…). Debe ser un **texto** y llegar precargado con el campo `consideracion` de
  `GET /ConsultaRecepcion`.
- **Accesorios:** la lista es fija en el código (RADIO, MANUAL CARRO, … ALFOMBRAS). Debe venir de
  `GET /ConsultaAccesorio` y mostrar **solo la descripción** de cada accesorio.

## Alcance

| # | Elemento | Estado |
|---|---|---|
| A1 | Novedad Comercial como texto, precargado con `consideracion` de la OS (corregido 21/10/2026; antes `observacion`) | Hecho |
| A2 | Accesorios desde `ConsultaAccesorio` (solo descripción) | En curso |

**Fuera de alcance:** guardar la recepción (`GuardaRecepcionNuevo`, que recibirá los códigos de los
accesorios marcados), fotos y el resto de pantallas.

## Historias de usuario

### HU-1 — Novedad Comercial de la O/Servicio (P1)

Como recepcionista, quiero ver la novedad comercial que trae la orden, para no tener que elegirla de
una lista que no corresponde.

**Escenarios de aceptación**

1. **Dado** una orden de `ConsultaRecepcion` con `consideracion` = `"CLIENTE PIDE REVISAR GPS"`,
   **cuando** abro *Datos Vehículos*, **entonces** *Novedad Comercial* es un campo de texto con ese
   valor.
2. **Dado** `consideracion` vacío, **entonces** el campo aparece vacío (ya no "Ninguna"). El campo
   `observacion` **no** se usa aquí (corrección del usuario, 21/10/2026).
3. **Dado** que edito el texto, **entonces** el cambio queda en el formulario de la recepción
   (máximo 200 caracteres, como los demás campos de novedades).
4. Ya no se muestra la lista fija de novedades comerciales.

### HU-2 — Accesorios del sistema (P1)

Como recepcionista, quiero marcar los accesorios que define el sistema, para registrar la recepción
con el mismo catálogo que usa el backend.

**Escenarios de aceptación**

1. **Dado** que abro una orden, **entonces** la app llama
   `GET /ConsultaAccesorio?usuario=<usuarioId>&orden=<número OS>&opcion=20&subsidiaria=<id>` con Bearer.
2. **Dado** la respuesta `{"results":[{"A1":"A1","A2":"RADIO","A3":"A2","A4":"MANUAL CARRO"}, …]}`,
   **entonces** cada fila aporta **dos** accesorios (`A1`/`A2` y `A3`/`A4`: código y descripción) y la
   lista muestra **solo la descripción**: RADIO, MANUAL CARRO, …
3. Los accesorios se ordenan por el número de su código (A1, A2, A3 … A30); el código se guarda para
   el guardado de la recepción, pero no se muestra.
4. Se omiten los pares sin descripción y los códigos repetidos.
5. **Dado** que la consulta está en curso, **entonces** la pestaña muestra un indicador de carga.
6. **Dado** un error (red, timeout, circuito abierto, sin sesión), **entonces** la pestaña muestra el
   mensaje y un botón **Reintentar**; el resto de la recepción sigue usable.
7. **Dado** una respuesta sin accesorios, **entonces** se ve "La orden no tiene accesorios para
   registrar." y no aparecen *Seleccionar/Deseleccionar Todo*.
8. Sin `API_BASE_URL` se usan los accesorios de ejemplo de hoy (FR-010 de la spec 002).

## Requisitos funcionales

| Id | Requisito |
|---|---|
| FR-001 | `ServiceOrder` DEBE guardar `consideracion` de `ConsultaRecepcion`. |
| FR-002 | `ReceptionForm.novedadComercial` DEBE iniciar con `order.consideracion`. |
| FR-003 | *Novedad Comercial* DEBE ser un campo de texto editable (máx. 200). |
| FR-004 | Los accesorios DEBEN obtenerse con `TallerRepository.fetchAccesorios(order)`, siguiendo `contracts/accesorios.openapi.yaml`. |
| FR-005 | `usuario` y `subsidiaria` DEBEN salir de la sesión global; `orden` es el número de la OS sin "OS"; `opcion` = `20`. |
| FR-006 | Cada `Accessory` DEBE guardar `codigo` y `name` (descripción); solo `name` se muestra. |
| FR-007 | La carga de accesorios DEBE manejar los estados cargando / error con reintento / vacío. |

## Requisitos no funcionales

- NFR-001: Reutiliza `Repositories.apiTaller` (token en caché, reintento ante 401, circuit breaker).
- NFR-002: Las pruebas usan datos ficticios.
- NFR-003: Solo cambian la pestaña *Accesorios* y el campo *Novedad Comercial*.

## Preguntas abiertas

1. [NEEDS CLARIFICATION] ¿Qué significa `opcion=20`? ¿Es fijo para la recepción o depende del
   tipo de trabajo / subsidiaria?
2. [NEEDS CLARIFICATION] ¿*Novedad Comercial* debe ser editable o solo lectura? (supuesto: editable)
3. [NEEDS CLARIFICATION] ¿El orden por código (A1…A30) es el correcto, o se respeta el orden en que
   llegan las filas?
4. [NEEDS CLARIFICATION] ¿`ConsultaAccesorio` necesita `taller`, `placa` o `identificacion` en
   algún caso? (el Swagger los acepta; hoy no se envían)

## Criterios de éxito

- SC-001: `flutter test --exclude-tags live` pasa con las pruebas nuevas.
- SC-002: En Chrome / celular, la OS `1025141913` muestra su `consideracion` en *Novedad Comercial* y
  los 30 accesorios de `ConsultaAccesorio` (solo descripción).
