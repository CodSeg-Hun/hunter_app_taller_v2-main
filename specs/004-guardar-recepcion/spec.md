# Especificación: Guardar la recepción (`POST /GuardaRecepcionNuevo`)

| Campo | Valor |
|---|---|
| Id | 004-guardar-recepcion |
| Rama | `logs-dispositivo` (no se integra a `main` hasta aprobar) |
| Estado | Hecho — envío real desde la app OK (20/10/2026). Fotos: spec 005 (21/10/2026) |
| Depende de | [002](../002-recepcion-api/spec.md) (sesión, `ApiTaller`) y [003](../003-recepcion-accesorios/spec.md) (accesorios con código) |
| Versión | 1 (20/10/2026): mapeo confirmado. 0.1 era la propuesta. |

## Contexto

Al pulsar **Finalizar recepción**, la app debe enviar todo lo capturado en *Datos Vehículos* y
*Accesorios* a `POST /GuardaRecepcionNuevo` (cuerpo `GuardarRecepcionDTO`, 41 campos de tipo string,
del Swagger). **Las fotos van por otra ruta** (spec posterior; el DTO no tiene campo de imágenes).

## Alcance

| # | Elemento | Estado |
|---|---|---|
| A1 | Armar `GuardarRecepcionDTO` desde la orden, la sesión y el formulario | ✅ Hecho |
| A2 | Enviar con `POST /GuardaRecepcionNuevo` (Bearer, token en caché, circuit breaker) | ✅ Hecho y probado con datos reales |
| A3 | Estados del botón: enviando, éxito, error con reintento | ✅ Hecho |
| A4 | **Vista previa del JSON antes de enviar** (pedido del usuario, 20/10/2026) | ✅ Hecho |
| A5 | **Pantalla de Recepción limpia tras un guardado exitoso** (pedido del usuario, 20/10/2026) | ✅ Hecho |
| A6 | **Envío de las fotos en base64 a su propia ruta** | ✅ Hecho en la [spec 005](../005-fotos-recepcion/spec.md): `ImagentoServerRecepcion`, antes de guardar |

**Fuera de alcance:** PDF (`GenerarPdf`) y correo.

**⏳ Pendiente — fotos (A6).** Hoy *Finalizar recepción* envía solo el DTO; las fotos se exigen (mínimo 3)
pero **no se envían**. `PhotoItem.base64` ya entrega cada imagen en base64. Falta que el usuario indique
la ruta (¿`ImagentoServerRecepcion`?, que en el Swagger es un GET con `archivobit` en la query), el
formato y si va antes o después de `GuardaRecepcionNuevo`. Se hará en la spec 005.

## Mapeo `GuardarRecepcionDTO` ⇐ app

Confirmado el 20/10/2026 con un JSON que el usuario envió con éxito a Desa. Origen: **S** = sesión
global · **O** = orden (`ConsultaRecepcion`) · **F** = formulario de recepción.

| Campo DTO | Valor | Origen | Estado |
|---|---|---|---|
| `usuario` | `usuarioId` | S | ✅ |
| `tecnico` | Usuario del login en **mayúsculas** (`halay` → `HALAY`) | S | ⏳ Agregado el 25/11/2026; falta confirmar con un envío real |
| `subsidiaria` | `subsidiaria.codigo` | S | ✅ |
| `taller` | `idTaller` | O | ✅ |
| `orden` | `idOrdenServicio` | O | ✅ |
| `idordenservicio` | `idOrdenServicio` | O | ✅ |
| `ordenServicio` | `ordenservicio` (`OS…`) | O | ✅ |
| `ordenNet` | `ordenservicio` (`OS…`) | O | ✅ |
| `cliente` | `identificacion` (cédula/RUC), **no** `idCliente` | O | ✅ (reconfirmado 20/10/2026) |
| `clienteNet` | `idCliente` | O | ✅ |
| `customer` | `identificacion` (cédula/RUC), **no** `idCliente` | O | ✅ (corregido 21/10/2026) |
| `vehiculo` | `idVehiculo` | O | ✅ |
| `vehiculoNet` | `idVehiculo` | O | ✅ |
| `empresa` | `empresaid` (`001`) | O | ✅ |
| `sucursal` | `sucursalid` | O | ✅ |
| `email` / `correo` | Email (editable). Con `MODO_DEBUG`, los dos van a `daristega@carsegsa.com` (`AppConfig.correoDebug`) para no escribir al cliente | F | ✅ |
| `recibe` / `recibea` | Recibe Cliente | F | ✅ |
| `entrega` / `entregaa` | Entrega Cliente | F | ✅ |
| `odometro` | Odómetro; vacío → `1` | F | ✅ (vacío → 1, 02/12/2026; antes 0) |
| `combustible` | Combustible %; vacío → `1` | F | ✅ (vacío → 1, 02/12/2026; antes 0) |
| `llave` | Cantidad Llave; vacío → `1` | F | ✅ (vacío → 1, 02/12/2026; antes 0) |
| `control` | Cantidad Controles; vacío → `1` | F | ✅ (vacío → 1, 02/12/2026; antes 0) |
| `fecha` | Fecha Entrega en **`dd-MM-yyyy`**; vacía → fecha del teléfono al guardar | F | ✅ (27/11/2026) |
| `hora` | Hora de Entrega `HH:mm`; vacía → hora del teléfono al guardar | F | ✅ (27/11/2026) |
| `accesorios` | Códigos marcados separados por coma (`A1,A2,…`); en demo, la descripción | F | ✅ |
| `novedad` | Novedades de *Observaciones* + ` \| Accesorios: ` + Novedades de *Accesorios* (solo las partes con texto) | F | ✅ (21/10/2026: las de Accesorios se juntan aquí) |
| `comentario` | Novedad Comercial | F | ✅ (ejemplo: "NADA") |
| `novedadA` … `novedadJ` | **Comentario de la foto 1 … 10** (`novedadA` = foto 1, `novedadB` = foto 2, …); vacío si no hay foto o comentario | F | ✅ (21/10/2026) |
| `recepcion` | `auditoria` de la orden (`[TABLET].[20/10/2026].[14:04:57:853]`); si no viene, se genera con la hora actual | O | ✅ (20/10/2026) |
| `opcion` | `""` | — | ✅ |
| `latitud` / `longitud` | GPS al finalizar; vacías si no hay ubicación | — | ✅ |

## Historias de usuario

### HU-1 — Ver el JSON antes de enviar (P1)

Como desarrollador/usuario, quiero ver el JSON exacto que se va a enviar, para validar el mapeo antes
de crear registros en el backend.

1. **Dado** que pulso *Finalizar recepción*, **entonces** se abre la ventana **"JSON a enviar"** con el
   DTO completo (41 campos, en el orden del Swagger, indentado) y **no** se envía nada todavía.
2. La ventana tiene **Copiar** (al portapapeles), **Cancelar** y **Enviar**.
3. **Dado** que faltan fotos, **entonces** la ventana se abre igual, pero *Enviar* está deshabilitado
   y dice "Faltan N fotos para enviar".
4. La traza del JSON en el log (`[GuardaRecepcionNuevo] {…}`, nunca incluye el token) está
   **comentada** en `reception_detail_screen.dart` con la nota `// HABILITAR SOLO PARA VER TRAZA quitar
   cuando este en PRODU` (20/10/2026). Para verla, descomentar las 2 líneas marcadas.
5. **Dado** que no hay sesión, **entonces** veo "Tu sesión terminó. Vuelve a iniciar sesión." y no se
   abre la vista previa.

### HU-2 — Enviar la recepción (P1)

1. **Dado** que pulso *Enviar*, **entonces** la app envía `POST /GuardaRecepcionNuevo` con ese mismo
   JSON (Bearer del token en caché) y muestra "Enviando…" sin permitir un segundo envío.
2. **Dado** una respuesta 2xx, **entonces** veo "Recepción registrada" con la respuesta del servidor y
   vuelvo a la búsqueda.
3. **Dado** un error, **entonces** veo el mensaje, el formulario conserva lo capturado y puedo volver a
   pulsar *Finalizar recepción*.
4. Sin `API_BASE_URL` (demo), *Enviar* no llama a ningún servidor y responde "Recepción registrada
   (demo, no se envió)".

### HU-3 — La pantalla de Recepción queda limpia tras guardar (P1)

Hoy, al volver de una recepción guardada, la búsqueda conserva los filtros y la orden ya registrada.

1. **Dado** un guardado exitoso, **cuando** pulso *Aceptar* en "Recepción registrada", **entonces**
   vuelvo a Recepción con los filtros (identificación, OS) vacíos, sin resultados y con el
   mensaje "Ingresa identificación u OS para buscar." (en demo, el listado completo).
2. **Dado** que salgo del detalle sin guardar (atrás, *Cancelar* o un error), **entonces** la búsqueda
   se conserva tal como estaba.

## Preguntas abiertas

1. ~~Mapeo de la tabla~~ **Resuelta (20/10/2026)** con el JSON real. `novedadA`…`novedadJ` = comentarios de las fotos 1–10 (21/10/2026).
2. ~~Formato de `accesorios`~~ **Resuelta:** códigos separados por coma.
3. [NEEDS CLARIFICATION] ¿Qué responde `GuardaRecepcionNuevo` en éxito y en error (texto/JSON)?
4. ~~Formato de `fecha` y `hora`~~ **Resuelta:** `dd-MM-yyyy` y `HH:mm`.
5. [NEEDS CLARIFICATION] ¿Se mantiene el mínimo de 3 fotos para finalizar, aunque las fotos aún no se
   envíen?
6. ~~¿Se puede probar el envío real?~~ **Resuelta:** el usuario lo probó desde la app el 20/10/2026 (OK).
7. ~~Fotos (A6)~~ **Resuelta** en la spec 005 (21/10/2026).
