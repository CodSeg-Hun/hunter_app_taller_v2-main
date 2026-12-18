# Especificación: Sesión global, token en caché y Recepción contra ApiTaller

| Campo | Valor |
|---|---|
| Id | 002-recepcion-api |
| Rama | `logs-dispositivo` (no se integra a `main` hasta aprobar) |
| Estado | En validación: implementado y con pruebas unitarias en verde; falta probar en el Samsung |
| Depende de | [001-login-https](../001-login-https/spec.md) (login en 2 pasos) |
| Versión | 2 (21/10/2026): filtros de búsqueda (HU-4, HU-5). v1 del 19/10/2026. |

## Contexto

Tras el login (`/LoginTaller`) la app solo guardaba algunos datos del usuario, pedía un token nuevo en
cada login y la pantalla de Recepción mostraba **datos de ejemplo** (`MockOrders.all`).

Esta spec hace tres cosas:

1. Guarda **todo** lo que devuelve `LoginTaller` en la sesión global, para usarlo en cualquier
   petición (por ejemplo, `usuarioId` como `usuario`).
2. Reutiliza el token mientras no venza y lo renueva solo cuando hace falta.
3. Hace que Recepción consulte `GET /ConsultaRecepcion` y muestre lo que devuelve el API.

## Alcance

| # | Elemento | Estado |
|---|---|---|
| A1 | Sesión global con todos los campos de `LoginTaller` | ✅ Hecho |
| A2 | Token de servicio en caché con renovación automática | ✅ Hecho |
| A3 | Recepción: búsqueda por placa, identificación u OS contra `ConsultaRecepcion` | ✅ Hecho (falta validar en el Samsung) |

**Fuera de alcance:** guardar la recepción (`GuardaRecepcionNuevo`), accesorios (`ConsultaAccesorio`),
fotos, listado inicial por fechas (`ConsultaRecepcionGeneral`) y el resto de pantallas (Chequeo,
Asignación, Calidad, Salida), que siguen con datos de ejemplo.

## Historias de usuario

### HU-1 — Datos del usuario disponibles en toda la app (P1)

Como desarrollador, quiero que los datos de `LoginTaller` queden en una sesión global, para enviarlos
en cualquier petición sin volver a pedirlos.

**Escenarios de aceptación**

1. **Dado** un login válido (`codigo` = `"1"`), **entonces** la sesión guarda `codigo`, `nombre`,
   `usuarioId`, `mensaje`, `super` (rol), `taller`, `convenio`, `usuarioNet` y `celular`, además de la
   subsidiaria elegida.
2. **Dado** que `LoginTaller` agrega un campo nuevo, **entonces** se puede leer sin cambiar el modelo
   (`session.dato('campoNuevo')`).
3. **Dado** que `respuesta` viene vacía o `codigo` ≠ `"1"`, **entonces** no se crea la sesión (spec 001).
4. **Dado** que el usuario cierra sesión, **entonces** la sesión y el token en caché se borran.

**Uso desde cualquier parte de la app:**

```dart
final s = Repositories.session!;  // sesión global (null = sin login)
s.usuarioId;            // "1161"  → parámetro `usuario` de ConsultaRecepcion
s.subsidiaria.codigo;   // "2"     → parámetro `subsidiaria`
s.taller;               // "13"
s.usuarioNet;           // "2402"
s.dato('celular');      // cualquier campo de LoginTaller, aunque no tenga propiedad
```

### HU-2 — Token reutilizado y renovado solo (P1)

Como usuario, no quiero esperar a que se genere un token en cada consulta ni ver errores cuando vence.

**Escenarios de aceptación**

1. **Dado** un token vigente en caché, **cuando** se hace cualquier petición, **entonces** se reutiliza
   y no se llama a `POST /Login`.
2. **Dado** que el token vence en menos de 60 s (campo `exp` del JWT), **entonces** se pide uno nuevo
   antes de la petición.
3. **Dado** que el API responde **401** con un token que parecía vigente, **entonces** se descarta, se
   pide uno nuevo y la petición se reintenta **una sola vez**. Si vuelve a dar 401, se muestra el error.
4. **Dado** dos peticiones simultáneas sin token, **entonces** se hace **una sola** llamada a `/Login`.
5. **Dado** que el token no es un JWT o no trae `exp`, **entonces** se reutiliza hasta que el API
   responda 401.

### HU-3 — Recepción con datos reales (P1)

Como recepcionista, quiero buscar una orden por placa, identificación u OS y ver los datos que tiene
el sistema, en lugar de datos de ejemplo.

**Escenarios de aceptación**

1. **Dado** que ingreso una OS (`1025141913`), **cuando** busco, **entonces** la app llama
   `GET /ConsultaRecepcion?usuario=<usuarioId>&orden=1025141913&subsidiaria=<id>` con Bearer y muestra
   la tarjeta con cliente y vehículo.
2. **Dado** que busco por placa o identificación, **entonces** se envía `placa` o `identificacion`.
   Solo se envían los criterios que tienen valor.
3. **Dado** que `results` viene vacío, **entonces** veo "No se encontraron coincidencias…".
4. **Dado** que entro a Recepción con el API activo, **entonces** la lista inicia vacía con el mensaje
   "Ingresa identificación u OS para buscar" (v2: sin placa) (no se cargan datos de ejemplo).
5. **Dado** un error de red, timeout o circuito abierto, **entonces** veo el mensaje del error y la
   pantalla sigue usable.
6. **Dado** que no hay sesión, **entonces** veo "Tu sesión terminó. Vuelve a iniciar sesión." y no se
   llama al API.
7. **Dado** que abro una orden, **entonces** el detalle (Datos Vehículos) muestra los datos del API.

**Mapeo de `results[i]` → `ServiceOrder`** (lectura de campos sin distinguir mayúsculas):

| Pantalla | Campo del API | Nota |
|---|---|---|
| OS | `ordenservicio` | `OS1025141913` |
| Producto | `producto` | |
| Lugar y Fecha | `lugar` | `Guayaquil, 19 OCTUBRE 2026` |
| Fecha (filtros) | `fecha` | `19 OCTUBRE 2026` → fecha; si no se puede leer, hoy |
| Cliente | `cliente` | |
| Cédula/RUC | `identificacion` | |
| Dirección | `direccion` | |
| Teléfono | `telefono` | |
| Email | `correo` | |
| Placa | `placa` | |
| Motor | `motor` | |
| Chasis | `chasis` | |
| Marca | `marca` | |
| Tipo | `TIP.:` dentro de `vehiculo` | El API no lo envía por separado |
| Modelo | `modelo` | |
| Color | `color` | |
| Comentario | `comentarioOS` | |
| C/V | `codigoVehiculo` | Supuesto, ver pregunta 2 |

También se guardan, para los siguientes pasos (guardar la recepción): `idOrdenServicio`,
`idOrdenTrabajo`, `ordenTrabajo`, `estadoOT`, `idCliente`, `idVehiculo`, `idTaller`, `Taller`,
`tipoTrabajo` y `anioVehiculo`.

### HU-4 — Sin filtro por placa (P1) — 21/10/2026

Pedido del usuario: la búsqueda de Recepción ya no filtra por placa.

1. El panel de filtros muestra solo **Identificación** y **OS**. El campo *Placa/Serie* queda
   **comentado** en el código (no borrado), por si se vuelve a necesitar.
2. `ConsultaRecepcion` ya no recibe `placa` desde la pantalla (el repositorio lo sigue aceptando).

### HU-5 — Buscar solo con un criterio (P1) — 21/10/2026

1. **Dado** que Identificación y OS están vacíos (o solo con espacios), **entonces** el botón
   **Buscar** está deshabilitado y Enter en el campo OS no busca.
2. **Dado** que escribo en Identificación **o** en OS, **entonces** *Buscar* se habilita al instante.
3. **Dado** que borro el texto, **entonces** *Buscar* vuelve a deshabilitarse.
4. *Limpiar* sigue disponible siempre.

> Tras recepcionar, la búsqueda se reinicia (filtros y resultados vacíos): ya cubierto por la spec 004,
> HU-3 (commit `9c37397`), y reverificado con el flujo sin placa.

## Requisitos funcionales

| Id | Requisito |
|---|---|
| FR-001 | `UserSession` DEBE guardar todos los campos de `LoginTaller.respuesta[0]` (propiedades + mapa `datos`). |
| FR-002 | La sesión DEBE ser accesible globalmente en `Repositories.session`. |
| FR-003 | El token de servicio DEBE guardarse en caché (`TokenServicio`) y compartirse entre el login y los repositorios. |
| FR-004 | El token DEBE renovarse si vence en menos de 60 s (`exp` del JWT). |
| FR-005 | Ante 401 DEBE renovarse el token y reintentarse la petición una sola vez. |
| FR-006 | Las peticiones simultáneas DEBEN compartir una sola renovación del token. |
| FR-007 | Al cerrar sesión DEBEN borrarse la sesión y el token. |
| FR-008 | Recepción DEBE seguir `contracts/recepcion.openapi.yaml` (`GET /ConsultaRecepcion`). |
| FR-009 | `usuario` y `subsidiaria` DEBEN salir de la sesión global, nunca del código. |
| FR-010 | Sin `API_BASE_URL`, Recepción DEBE seguir con datos de ejemplo (igual que hoy). |
| FR-011 | Las demás operaciones de `TallerRepository` siguen con datos de ejemplo en esta spec. |

## Requisitos no funcionales

- NFR-001: El token y las claves nunca se imprimen ni se guardan en archivos versionados.
- NFR-002: Las pruebas usan datos ficticios, nunca datos reales de clientes.
- NFR-003: Se reutilizan `ApiClient` y el `CircuitBreaker` compartido de la spec 001: `/Login`, `/LoginTaller` y `/ConsultaRecepcion` pasan por el mismo circuito (3 fallos → 30 s abierto). Un 401 no cuenta como fallo.
- NFR-004: Las pantallas solo cambian en lo necesario para el mensaje inicial de Recepción (HU-3.4).

## Preguntas abiertas

1. [NEEDS CLARIFICATION] ¿`ConsultaRecepcion` acepta varios criterios a la vez (placa + OS)? Hoy se
   envían todos los que tengan valor.
2. [NEEDS CLARIFICATION] ¿"C/V" de la pantalla corresponde a `codigoVehiculo`?
3. [NEEDS CLARIFICATION] ¿Qué responde el API cuando no encuentra la orden (`results: []`, otro
   formato o un código de error)?
4. [NEEDS CLARIFICATION] ¿Se quiere un listado inicial (por ejemplo, las órdenes del día con
   `ConsultaRecepcionGeneral`) en lugar de la lista vacía?
5. ~~¿El token expira a la hora?~~ **Resuelta (19/10/2026):** el token real de Desa trae `exp` a 60 min.

## Criterios de éxito

- SC-001: `flutter test --exclude-tags live` pasa, incluidas las pruebas nuevas de esta spec.
- SC-002: `flutter test test/live` busca la OS de `config/prueba.json` contra Desa.
- SC-003: En el Samsung, al buscar una OS real se ven los datos del API y no los de ejemplo.
- SC-004: Ningún token, clave ni dato real de cliente aparece en git.
