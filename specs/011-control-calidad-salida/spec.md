# Especificación: Control de Calidad y Salida de Vehículos

| Campo | Valor |
|---|---|
| Id | 011-control-calidad-salida |
| Rama | `control-de-calidad` |
| Estado | En validación — Salida y Calidad (Técnico, Supervisor y Entrega) conectadas al API. Versión 0.1.1+35 (25/11/2026) |
| Origen | Código Android y RESTlet `HU_EC_RS_PR_CALIDAD.js` compartidos por el usuario (23–24/11/2026) |

## Reglas de pantalla (decisiones del usuario)

- **Misma estructura que la pantalla original** (commit `a0b30f6`/`aa6d17f`): pestañas, búsqueda →
  lista de O/Servicio → cabecera, secciones y botones. Lo que el API no tiene conserva su control y
  solo cambia el mensaje (HISTORIAL 27/10; reclamado el 24/11).
- **Sin datos inventados**: si el API no trae datos, la sección dice "Sin …"; el mock no se muestra
  en las pantallas conectadas.
- **Mensajes simples**: en pantalla nunca códigos HTTP, JSON ni nombres de rutas; el detalle queda
  en la traza `[API]` del logcat (compilación con `MODO_DEBUG`).
- **Todas las llamadas llevan `subsidiaria`** (Android no la enviaba). `usuario` = `usuarioId`.

## Salida de Vehículos

| Paso | Ruta | Parámetros |
|---|---|---|
| Lista | `GET /ConsultaRecepcionGeneral` | `opcion=8`, `fechaini`, `fechafin` (`dd/MM/yyyy`), `usuario`, `subsidiaria` |
| Contadores | `GET /ConsultaRecepcionGeneral` | igual con `opcion=9` |
| Acta de salida | `GET /GenerarEntregaVehiculo` | `usuario`, `cliente` = cédula (`CLI`), `orden` = `ORDENET` **sin "OS"** (corregido el 30/11/2026), `vehiculo` = `VEH`, `firma` = `""`, `envio` = `"S"`, `subsidiaria` |

- Opción 8: `{"results":[{RECE, ORDE, ORDENET, ENTR, RECI, VEH, CLI, CLIE, VEHI, TURID, TALL, CATE,
  TRAB, TIPO, CODTP}]}`. Opción 9: `{"results":[{CANT, TIP, ORI}]}` (Salida, Aprobacion, Control,
  Revision, Recepcion, Total). Se agrega la etapa **Aprobación**.
- La etapa se lee del **texto** (`TIPO`/`TIP`). Confirmado el 25/11 en Desa: **`TIPO` = "CONTROL
  CALIDAD", `CODTP` = 3** (OS1025141924).
- Los botones de estado usan los contadores de la opción 9 y las tarjetas la lista de la opción 8,
  como Android (decisión del usuario: "si el back me devuelve, no cambies nada"). **El backend no
  los cuadra**: 25/11, rango 25/11/2025–25/11/2026 → opción 9 Total 7 (Recepción 5, Revisión 1,
  Control 1) y opción 8 solo 3 filas. Reportar.
- Solo una orden en **Control** muestra *Generar Salida*; mensaje de Android ("Desea Generar la
  Salida de la Orden de Servicio.: OS… / Cliente.: …", colores `#30535F` y `#004993`); con *Sí* →
  `GenerarEntregaVehiculo`. Éxito: "O/Servicio X enviada a Salida." (texto original). Error: aviso
  común (`RespuestaDialog`). Sin probar: genera el acta real.
- Busca solo al pulsar *Buscar*.
- **Fechas** (25/11/2026): Fecha Inicio libre, por defecto hoy; **Fecha Final bloqueada en hoy**
  aunque cambie la Inicio → se consulta de la Inicio a hoy.
- En pantallas bajas (celular en horizontal) toda la pantalla se desplaza (filtro, estados y lista)
  para no desbordar (A24, 25/11/2026). Prueba: `test/horizontal_test.dart`.

## Control de Calidad

Buscar por número de OS (todas las pestañas): `ConsultarDatosControlNetsuite` **opción 3** (vehículo,
cliente, dispositivo) → **opciones 1 y 2** en paralelo con `vehiculo` = `codigovehiculo`. La OS sale
en la lista original; al tocarla se abre su detalle.

**Validaciones del RESTlet:** O/T en estado 2 (Chequeado); OS con Clase y Departamento; excluye
`TAG = LOJ - LOJACK`. Opción 2: O/T con orden de fabricación, solo la primera O/T, 10 parámetros
fijos (`cal` 001, `sucursal` 001, `tpar` TEC/PRO). Opción 3: `PHV = S`, excluye `OPE - BLOQUEO DE
OPERACIONES`. Busca la OS por texto: acepta `1025141809` u `OS1025141809`, no el id interno.

### Técnico

- *Datos del Producto* ("Orden Servicio OS… · producto / Vehículo: marca / modelo"), *Fotos de
  soporte* (máx 10) y **Guardar chequeo** = subir las fotos: `POST /ImagentoServerRecepcion` con
  `orden` = `ordenservicio` = **id de la orden de servicio** (3447728, pedido del usuario 24/11),
  `origen=CDC`, `secuencial` 1…N. Solo se reenvían las no confirmadas.
- Lógica de Android: si la opción 1 no trae la orden → "No existen Datos".

### Supervisor

- Al elegir la OS, además: `ConsultarDatosControl` (3S) opciones **1** (datos del vehículo), **2**
  (combo) y **5** (fotos), con `ordenServicio` = id interno, `vehiculo`, `empresa=001` (el Swagger la
  pide; Android no la pasa), y `ConsultarComando` **opción 2**.
- *Datos del Vehículo* y *Calificar Productos* (los 10 parámetros) con combo **BUENO / MALO** (del
  combo del 3S; el `000` vacío nunca se ofrece). **Todo empieza en "Seleccione"**: se ignoran el
  `000` del 3S y el `001` fijo del RESTlet (pedido del usuario, 24/11).
- **Lógica de control de Android** (`onPostExecute`): si falta cualquiera de vehículo, orden,
  parámetros, fotos o combo → "No puede continuar en el proceso faltan datos: …" y no se muestran
  *Aprobar / Rechazar*.
- **Aprobar** = `POST /GuardarCabecera` (`orden` = id interno, `vehiculo`, `sucursal`,
  `listadovehiculo` = `secuencial` de los parámetros del vehículo en MALO, `listadocalificar` =
  `secuencial-item` de los parámetros en MALO). Exige todo calificado. **Al grabar bien, la pantalla
  se limpia** (pedido del usuario, 25/11: evita confusión y doble envío). **Rechazar** no tiene ruta:
  solo avisa.
- *Fotos del Técnico*: las de la opción 5; si llegan dañadas, "No se pudo mostrar N foto(s) del
  técnico".

### Entrega

- *Datos del Dispositivo* (Cliente, Vehículo) y *Detalle del Servicio* = comandos de
  `ConsultarComando` opción 2.
- **Opción A (vigente, como Android, decisión del 24/11):** tocar un servicio → "Mensaje de
  confirmación: Está seguro que desea ejecutar el comando : X" → (debug: JSON) → `POST
  /EjecutarComando` (`opcion=3`, `vid`, `idproducto`, `idcomando`, `idtipo`, `datami=""`, `orden` =
  id interno, `origen=M`). **Va a la unidad real.** El `result` queda debajo del servicio.
- **Se quitó "Registrar entrega"** (Android no lo tiene; pedido del usuario 24/11). Pendiente
  preguntar al backend si debía hacer algo (¿`GenerarEntregaVehiculo`?).
- **Opción B (NO implementada):** marcar varios y enviarlos con un botón. Requisito si se hace: un
  aviso con cuál comando se está ejecutando ("Ejecutando 2 de 3: …") y qué respondió cada uno.
- Bloqueada hasta el chequeo del técnico (guardado en la app o fotos del API), como el original.

## Hallazgos del backend (reportar)

| # | Ruta | Hallazgo |
|---|---|---|
| 1 | `ConsultarDatosControl` opción 5 | La imagen vuelve en base64 **todo en MAYÚSCULAS** (dañada). Lo enviado sí tiene minúsculas (JPEG válido, 24/11) |
| 2 | `ConsultarDatosControl` opción 1 | Cambió 3 veces el 24/11: `codigo` "001" → `codigo` null + `secuencial` "001" → **400 "No se existen datos"** (misma consulta) |
| 3 | `ConsultaRecepcionGeneral` | Opción 9 cuenta órdenes que la opción 8 no devuelve (7 contra 3) |
| 4 | `ConsultaRecepcionGeneral` opción 8 | Sin datos responde `{"results":}` (JSON inválido) |
| 5 | `GuardarCabecera` | HTTP 500 con cuerpo vacío (23/11, listados vacíos). Falta probar con datos completos |
| 6 | RESTlet opción 3 | Cae a `[]` si el ítem no tiene FAM (`split("-")[1]`) |
| 7 | `ImagentoServerRecepcion` (CDC) | El comentario de la foto no vuelve en la opción 5 (`descripcion` null) |

## Documentos relacionados

- [`contracts/control-calidad-salida.openapi.yaml`](contracts/control-calidad-salida.openapi.yaml):
  rutas, parámetros y respuestas del backend.
- `tasks.md`: avance de esta spec.
- `../../BITACORA.md`: control de cambios, decisiones y pendientes (incluye A1–A13 de la revisión
  contra el original).
- Trazas del Supervisor y revisión de pantallas del 23–24/11: en git, commit `ca3357f`.
