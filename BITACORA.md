# Bitácora — Hunter Taller (app Flutter)

Control de cambios, decisiones y pendientes. **Lo más reciente arriba.** Cada entrada: fecha ·
versión / commit · qué cambió · decisiones · pendientes. El detalle de cada funcionalidad está en
`specs/NNN-nombre/spec.md`, su avance en `tasks.md` y las rutas del backend en `contracts/`; lo anterior al 25/11/2026 está en
`specs/HISTORIAL.md`.

## Estado actual

| Campo | Valor |
|---|---|
| Rama | `main` (se fusionó `Observaciones` el 02/12) |
| Versión | 0.1.1+12 (APK Desa, Desa-DEBUG y Prod generadas el 02/12) |
| Último commit | `2efb5b8` — Observaciones: acta de recepción como Salida, técnico al finalizar y orden de Calidad |
| Pruebas | 325/325 (`flutter test --exclude-tags live`) |
| Celulares | A56 `R5CY415LV8E` (Desa-DEBUG +10) · A24 `R58W60VYNTF` (+36 de desarrollo) · tablet SM-X205 `R9YT90FGGAZ` (`flutter run` Desa) |

## Pendientes

### Backend (reportar)

| # | Ruta | Hallazgo |
|---|---|---|
| B1 | `ConsultarDatosControl` 5 | La foto del técnico vuelve en base64 **todo en MAYÚSCULAS** (dañada); lo enviado sí es un JPEG válido. El comentario de la foto no vuelve |
| B2 | `ConsultarDatosControl` 1 y 5 | Pasaron a **400 "No se existen datos"** el 24/11 15:41 con la misma consulta que antes respondía |
| B3 | `ConsultaRecepcionGeneral` | Opción 9 cuenta órdenes que la opción 8 no devuelve (7 contra 3); opción 8 vacía responde `{"results":}` |
| B4 | `GuardarCabecera` | HTTP 500 con cuerpo vacío (con listados vacíos, 23/11). Falta probar con datos completos |
| B5 | RESTlet calidad, opción 3 | Cae a `[]` si el ítem no tiene FAM |
| B6 | "Registrar entrega" | ¿Debía hacer algo? (¿`GenerarEntregaVehiculo`?) |
| B7 | `ConsultaAccesorio` | Significado de `opcion=20` sin confirmar |
| B8 | `ActualizarOrden` | Para CHE responde `estado` "11": confirmar que es su código interno |
| B10 | `ConsultarDatosControlNetsuite` | OS1025141935 (chequeo FINALIZADO, etapa REVISION TECNICA en `ConsultaRecepcionGeneral`) responde `{"results":[]}` en las opciones 1, 2 y 3, con y sin "OS" (01/12 12:22). Con 1025141933 y 1025141809 sí responde: revisar en NetSuite qué filtro del RESTlet no cumple (O/T en estado Chequeado, Clase/Departamento de la OS, PHV, orden de fabricación) |
| B9 | `GenerarDocumentoPdf` | Confirmar `sucursal` (la app manda la de la OS en Recepción y "0" en Salida, que no la trae) y si se llama también sin firma. REVEH: el acta firmada queda en `…_OS_OS…` y la de `GenerarEntregaVehiculo` en `…_OS_…`: ¿cuál vale? |

### Decisiones del usuario (revisión de pantallas contra el original `aa6d17f`)

Ventanas o elementos que no estaban en el original y no tienen pedido registrado. Para cada uno:
¿se queda o se revierte?

| # | Pantalla | Qué |
|---|---|---|
| A1–A2 | Asignación | Aviso "Grabando asignación…" que bloquea la pantalla y aviso "Asignación guardada" en lugar del SnackBar |
| A3 | Asignación | Campo "Comentario Técnico" oculto (el guardado no tiene dónde enviarlo) |
| A4 | Asignación | El combo Taller no aparece mientras carga o si falla |
| A5–A6 | Recepción | Ventana "Faltan N fotos" en lugar del SnackBar; estados "Verificando…" / "La OS ya tiene recepción" |
| A7 | Chequeo | Diálogo "Fotos sin subir" |
| A8 | Chequeo / Novedad | Avisos que bloquean la pantalla ("Grabando…", "Subiendo fotos…") |
| A9–A11 | Chequeo | Diálogo de resultado en la recepción del técnico; "Chequeo registrado" movido al listado; diálogo "Chequeo grabado" |
| A12 | Todas las que graban | Ventana "No se guardó" también en la versión del usuario |
| A13 | Login | Ícono "i" y diálogo "Versión instalada" |
| S4–S5 | Salida | "JSON a enviar" también en un GET (debug); texto rojo del error de consulta |

### Pruebas que escriben (con cuidado)

- *Generar Salida* con la OS en Control (OS1025141924): genera el acta real.
- *Aprobar* en Supervisor con una OS que traiga todos los datos.
- Ejecutar un comando en la unidad (tener a mano DESBLOQUEAR ENCENDIDO).

## Por qué el código es así (decisiones vigentes)

Lo que antes estaba en los comentarios del código, con su fecha.

**Tiempos de espera**
- `timeoutConsulta` = 90 s: en producción ConsultaSupervisor tardó 19–21 s y con 15 s salía "El
  servidor no respondió" (13/11).
- `timeoutGuardado` = 90 s: el guardado de la recepción tardó más de 15 s porque el backend genera
  el PDF y el correo (21/10).
- `timeoutEscritura` = 45 s: GuardartecnicoAsignadoSysHunter tardó 6–9 s en Desa y más de 15 s por
  datos móviles (05/11).
- `timeoutChequeo` = 4 min: Grabatrabajos se cortaba con 45 s (09/11).
- `timeoutAsignacion` = 3 min, con reintentos si se corta la conexión: un corte a los 11 s dejó una
  asignación sin guardar (12/11).

**Rarezas del backend que maneja la app**
- Grabatrabajos responde HTTP 200 aunque falle ("Error al procesar…"): se revisa el `mensaje` (05/11).
- GuardartecnicoAsignadoSysHunter: CODIGO 3 "TURNO YA FUE ASIGNADO" sí guarda; con HTTP 200 no es
  error (05/11). Usa `UsuarioNet` (2650), no `usuarioId` (1617).
- Desa manda ids con decimales ("2650.0", "1161.0").
- GuardaRecepcionNuevo puede grabar aunque responda 500: se prevalida con `ConsultaRecepcion` (12/11).
- ImagentoServer (foto del chequeo) pasó de GET a POST con `FotoDTO` (09/11).
- Netsuite rechaza el `usuarioId` en `custrecord_ht_ot_tecnicoasignacion`: el técnico va con su
  código de Netsuite (09/11).
- ConsultarIncidencias responde 400 "No se existen datos" cuando no hay incidencias.
- `ConsultarDatosControl` 1 cambió de forma el 24/11: `codigo` "001" → `codigo` null y
  `secuencial` "001"; la app acepta las dos.
- En Salida la etapa se lee del texto (`TIPO`/`TIP`): `CODTP` y `ORI` no coinciden entre sí.

**Reglas del usuario**
- Pantallas conectadas con la **misma estructura que la original**; lo no implementado solo cambia
  el mensaje (27/10, reiterado 24/11).
- **Sin datos de mock** en pantallas conectadas y **mensajes simples** (sin HTTP, JSON ni rutas);
  el detalle va en la traza `[API]` del logcat (24/11).
- Las consultas solo se lanzan al pulsar *Buscar* (Asignación, Novedad y Chequeo 13/11; Salida 23/11).
- `MODO_DEBUG`: muestra "JSON a enviar" y "Respuesta del servidor" (30/10); la versión del usuario
  envía directo. En debug se vuelca el base64 de las fotos de Calidad al logcat (`[B64]`, 24/11).
- Fotos: solo `cODIGO` "1" cuenta como foto subida. Máximo 10 por recepción.
- Calidad (24–25/11): combo solo BUENO/MALO y todo empieza en "Seleccione"; foto del técnico con el
  id de la orden; `ConsultarComando` con opción 2; lógica de control de Android en Supervisor;
  Entrega ejecuta un comando por toque y no tiene "Registrar entrega"; al Aprobar se limpia la
  pantalla.
- Salida (25/11): Fecha Inicio libre y Fecha Final fija en hoy; en horizontal toda la pantalla se
  desplaza.
- Recepción: la tarjeta muestra la O/Trabajo y la descripción del producto (`item`) (23/11).
- Asignación: "Comentario Técnico" oculto porque el guardado no tiene campo (05/11). Recepción: el
  campo Placa/Serie se dejó comentado para poder reactivarlo (21/10).
- Login: ids de subsidiaria Ecuador 2, Perú 3, Colombia 4, Chile 5 (15/10).

**Preguntas abiertas**
- `ConsultaData` con técnico "0" (TODOS) devuelve vacío.
- `cv` ← `codigoVehiculo` es un supuesto.
- Vid/Ip del dispositivo se editan pero no se envían: falta definir el campo con el backend.
- "Turno" no tiene pantalla asignada.

## Entradas

### 02/12/2026 — APK 0.1.1+12 (Desa, Desa-DEBUG y Prod) y paso a `main`

- Compiladas del commit `2efb5b8` (rama `Observaciones`), release ofuscadas, en
  `build/app/outputs/flutter-apk/`: `HunterTaller-0.1.1+12-Desa.apk` (`:9444/ApiTallerDesa`,
  MODO_DEBUG false), `-Desa-DEBUG.apk` (`:9444/ApiTallerDesa`, true) y `-Prod.apk` (`:9443/ApiTaller`,
  false). Servidor verificado dentro de cada APK. Se sube a +12 porque ya existían las +11 del 01/12.
- `Observaciones` se pasa a `main`.
- Aviso: Prod usa las mismas credenciales de servicio que Desa.

### 02/12/2026 — Se oculta la entrada "Original" de Chequeo (rama `main`, sin commit)

- Pedido del usuario: quitar de la vista las pantallas de Chequeo con datos de ejemplo. Se comentó en
  `main_shell.dart` la línea que agrega `AppSections.chequeoOriginal` después de *Chequeos*; el código
  de `lib/screens/chequeo_original/` y la sección siguen en el proyecto (descomentar para volver).
- `test/chequeo_original_test.dart` ahora comprueba que "Original" no aparece. 325/325.

### 02/12/2026 — Chequeo: al finalizar se toma el técnico actual; sin técnico no se graba (rama `main`, sin commit)

- Probado en la tablet (OS1025141939): *Finalizar* dio **HTTP 500 sin cuerpo** (62 s y 15 s) con
  `idtecnico` vacío en la O/T 172726. Esa O/T estaba asignada al 2650 (el supervisor), que
  `ConsultaData`/`ConsultaSupervisor` devuelven como `idtecnico` "0" SIN ASIGNAR; al reasignar al 2402,
  la 172727 respondió "REASIGNADO" pero la 172726 y la 172728 "TURNO NO SE CAMBIO". Además la lista de
  Chequeos no se volvió a consultar, así que la app mandó el técnico viejo. Tras el 500, la 172726
  **desapareció de la lista** (Grabatrabajos pudo procesarla igual): revisar en NetSuite.
- Pedido del usuario: consultar el técnico al grabar y, si aun así no tiene, avisar.
  - *Finalizar* repite la consulta del listado (`ConsultaData`, mismos filtros, solo esa OS) y toma el
    técnico actual de cada O/T (`ChequeoFormState.refrescarTecnicos`, aviso "Verificando técnico
    asignado…").
  - Si alguna O/T por grabar sigue sin técnico, **no se llama a Grabatrabajos**: ventana "Sin técnico
    asignado" con las O/T y "Asígnale un técnico en Asignación y vuelve a Finalizar".
- El cuerpo de Grabatrabajos no cambió; el estado TRABAJANDO del 02/12 es "B" en el catálogo.
- Pruebas nuevas en `chequeo_form_screen_test.dart` (técnico reasignado con el chequeo abierto; O/T
  sin técnico no graba). 325/325.
- **Pendiente backend:** que Grabatrabajos con `idtecnico` vacío responda un mensaje y no un 500
  vacío; y por qué una O/T asignada al supervisor queda como SIN ASIGNAR.

### 02/12/2026 — Recepción de mostrador: ver el acta y firmar después de guardar, como Salida (rama `main`, sin commit)

- Pedido del usuario: "en recepción debe de visualizar el pdf y luego firmar y luego afectar para
  que salga el pdf con la firma, el comportamiento similar a las firmas de entrega".
- Antes (30/11–01/12) la firma se tomaba en la pestaña de datos, **antes** de enviar, sin ver el PDF.
  Ahora, igual que Salida: *Finalizar recepción* graba (fotos + `GuardaRecepcionNuevo`, sin acta) y,
  si quedó registrada (no `yaRegistrada`), abre **Acta de Recepción · OS…**
  (`lib/screens/reception/acta_recepcion_screen.dart`, espejo de `ActaEntregaScreen`): PDF
  (`fetchRutaActaRecepcionMostrador`, tipo RECEP, `orden` con "OS") + firma opcional + *Enviar acta*
  → `POST /GenerarDocumentoPdf` con la firma (vacía si no firmó), con *Reintentar* si falla.
- Se quitó la firma de `VehicleDataTab` y el campo `ReceptionForm.firma`; `EnvioRecepcion` ya no
  conoce el acta (antes tenía el paso *Acta con la firma del cliente* y *Reintentar acta* dentro de
  la ventana de envío). La lógica pasó a `_generarActa` en `reception_detail_screen.dart`.
- Nuevo método `fetchRutaActaRecepcionMostrador` (`TallerRepository`, antes solo existía
  `fetchRutaActa` para Chequeo con `WorkOrder`; este recibe `ServiceOrder`).
- Pruebas: se quitó el grupo "Acta con la firma del cliente" de `envio_recepcion_test.dart` y la
  prueba de que la firma no va en `GuardaRecepcionNuevo` de `guardar_recepcion_test.dart` (ya no
  aplican, el campo no existe); se ajustó `recepcion_flujo_test.dart` al nuevo flujo.
- **Corrección (probado en la tablet SM-X205, OS1025141939):** pantalla roja `!_debugLocked` y
  "Finalizar" enviado dos veces. `GuardaRecepcionNuevo` y `GenerarDocumentoPdf` se grabaron **una
  sola vez** ("Recepción Generada con exito" / "Recepción enviada con exito"); el segundo envío lo
  frenó la prevalidación ("YA REGISTRADA"). Causa: `_enviando` se liberaba al cerrar la ventana de
  envío, antes del acta; mientras `GenerarDocumentoPdf` tardaba 8,6 s sin aviso, *Finalizar* volvió a
  estar habilitado, se pulsó otra vez y al final los dos flujos hicieron `Navigator.pop` (doble
  cierre). Ahora `_enviando` dura todo el flujo (también bloquea Atrás) y se muestra el aviso
  "Generando acta…". Prueba nueva en `recepcion_flujo_test.dart`. 323/323.

### 02/12/2026 — Control de Calidad: `ActualizarOrden` sin "OS" probado y **revertido** (rama `main`, sin commit)

- Pedido del usuario: enviar el número de la orden sin la OS en Control de Calidad. Se cambiaron las 3
  llamadas a `ActualizarOrden` (TEC, CCS, EJC) de `o.os` a `o.ot.ordenServicio`.
- Probado en la tablet (OS1025141939, id 3470278): con `orden` = `1025141939` el servidor respondió
  HTTP 200 pero `"mensaje":"Error, verifique la orden de servicio"` (TEC estado 16, CCS estado 15).
  La app no lo mostraba (va en segundo plano).
- Réplica directa en Desa con el mismo cuerpo y `orden` = `OS1025141939`: TEC y CCS respondieron
  **"Modificado........"** (con esto quedó registrada la auditoría de esa OS).
- **Revertido:** Calidad vuelve a mandar `o.os` ("OS…"), como Recepción, Asignación, Chequeo y Salida y
  como dice el spec 012. `ActualizarOrden` necesita la orden con "OS".
- Luego se volvió a probar TEC y CCS sin "OS" y, a pedido del usuario, **quedaron otra vez con "OS"**
  (`o.os`), igual que EJC: `ActualizarOrden` solo acepta la orden con prefijo.
- Pedido del usuario: la foto del técnico (`ImagentoServerRecepcion` CDC) manda en **`orden` el número
  de la OS sin "OS"** (`1025141940`); `ordenservicio` sigue con el id (`3470xxx`). Antes los dos
  campos llevaban el id. `ControlCalidadMapper.foto` y `enviarFotoControl` reciben `orden` (número) y
  `ordenServicio` (id). Falta probarlo en Desa.
- Pedido del usuario: `GuardarCabecera` (Aprobar del supervisor) manda en **`orden` el número de la
  OS sin "OS"** (`ordenservicio` de la opción 1, p. ej. `1025141940`) en lugar del id. Falta probarlo
  en Desa.
- `GuardarCabecera`, `ImagentoServerRecepcion` (CDC) y las consultas de Calidad respondieron bien;
  después de `GuardarCabecera`, `ConsultarDatosControl` 1 y 5 dan 400 "No se existen datos" (B2).

### 01/12/2026 — Salida: el acta de entrega se muestra después de generar la salida y con "OS" (rama `013-datos-dispositivo`, sin commit)

- En la tablet no se veía el acta de entrega (OS1025141936). Dos causas, probadas en Desa:
  1. El acta de entrega **no existe** hasta `GenerarEntregaVehiculo` (404 en todas las variantes
     de nombre) y la pantalla la pedía antes.
- Nuevo orden: confirmación → `GenerarEntregaVehiculo` (`envio` N) → **Acta de Entrega** (PDF +
  firma, sin volver atrás, botón *Enviar acta*) → `GenerarDocumentoPdf` REVEH → se vuelve a
  consultar.
- **Nombre del PDF = "OS_" + la `orden` que recibió quien lo generó.** Al probar (1025141936),
  `GenerarEntregaVehiculo` (sin "OS") creó `…_OS_1025141936.pdf` y la pantalla, que por un cambio
  mío pedía REVEH con "OS", buscaba `…_OS_OS1025141936.pdf` (404). REVEH vuelve a sin "OS". RECEP
  sigue con "OS" porque ese PDF lo genera `GenerarDocumentoPdf` con "OS".
- Probado en la tablet (OS1025141936): `GenerarEntregaVehiculo` "Generada", el acta (`…_OS_1025141936.pdf`)
  se ve, firma y `GenerarDocumentoPdf` REVEH "Generada / Enviado".
- **Pendiente:** `GenerarDocumentoPdf` REVEH (con "OS") crea el acta firmada como
  `…_OS_OS1025141936.pdf` (17 KB), otro archivo que el de `GenerarEntregaVehiculo` (`…_OS_…`, 15 KB,
  sin firma); confirmar con backend cuál es el que vale.

### 01/12/2026 — Chequeo: `Grabatrabajos` sin técnico asignado manda `idtecnico` vacío (rama `013-datos-dispositivo`, sin commit)

- Probado en la tablet (OT0000172718): Netsuite rechazó *Finalizar* con "valor de campo no válido
  2650 para custrecord_ht_ot_tecnicoasignacion". ConsultaData traía la O/T con `idtecnico` vacío
  ("SIN ASIGNAR") y la app, desde el 09/11 (`3fdf4d0`), usaba entonces el `UsuarioNet` de quien
  graba (2650, el supervisor): `idtecnico` = `idsupervisor`.
- Antes funcionaba porque las O/T probadas tenían técnico asignado y nunca se usó ese reemplazo. Esta
  O/T se había asignado al 2650 (el mismo supervisor), asignación que no quedó como técnico.
- Ahora `idtecnico` es **solo** el técnico asignado a la O/T; sin técnico va **vacío**.
  `RecepcionDocumentoTecnico` sigue igual (asignado o UsuarioNet).
- Probado en la tablet: tras reasignar al 2402, *Finalizar* mandó `idtecnico` 2402 y respondió
  "ORDEN ACTUALIZADA CON EXITO". No se envió ningún Motivo (`GrabaIncidencia`) al finalizar.
- **Pendiente:** confirmar que Netsuite acepta *Finalizar* con `idtecnico` vacío.

### 01/12/2026 — Chequeo: el acta de recepción vuelve a pedirse con "OS" (rama `013-datos-dispositivo`, sin commit)

- Probado en la tablet (Desa, OS1025141935): la recepción firmada se registró y `GenerarDocumentoPdf`
  RECEP respondió `"RESULTADO": "Generada"`, pero en Chequeo › Recepción de Taller no salía el acta.
- Causa: el servidor arma el nombre del PDF con lo que recibe en `orden`. `GenerarDocumentoPdf`
  (con "OS") lo dejó en `…_645107_OS_OS1025141935.pdf` (existe, 458 KB) y `RutaDocumentoFirma` (sin
  "OS" desde el 30/11) devolvía `…_OS_1025141935.pdf` (404).
- `RutaDocumentoFirma` RECEP vuelve a enviar `orden` **con** "OS", como antes del 30/11; REVEH sigue
  sin "OS". **Pendiente:** al probar Salida, ver si REVEH tiene el mismo desfase con
  `GenerarDocumentoPdf`.

### 01/12/2026 — La firma del cliente va en `GenerarDocumentoPdf` (rama `013-datos-dispositivo`, sin commit)

- Ruta nueva **`POST /GenerarDocumentoPdf`** (`GenerarPDF_DTO` del Swagger de Desa, cuerpo JSON):
  `usuario`, `cliente` (cédula), `orden` (con "OS"), `vehiculo`, `sucursal`, `firma` (PNG base64),
  `ordenNetsuite` (id interno de la OS), `vehiculoNetsuite`, `subsidiaria` y `tipo`.
- **Recepción:** la firma ya **no** va en `GuardaRecepcionNuevo` (el Swagger no tiene `firma`); queda
  en el formulario y, **ya registrada la recepción**, la ventana de envío agrega el paso *Acta con la
  firma del cliente* (`tipo` RECEP). Sin firma no se llama. Si falla, la recepción sigue registrada y
  la ventana ofrece *Reintentar acta*.
- **Salida:** `GenerarEntregaVehiculo` con **`envio` = N** y `firma` vacía (ya no hay riesgo con el
  largo de la URL); al salir bien, `GenerarDocumentoPdf` `tipo` REVEH con la firma (vacía si no
  firmó: con `envio` N el acta sale de aquí). Si falla, *Reintentar*.
- La traza `[API]` resume `firma` como `<base64 N caracteres>`.
- Pruebas: 326/326 (sin las `live`; las 2 de login live fallan porque `config/desa.json` tiene el
  usuario de ejemplo).

### 30/11/2026 — Firma del cliente opcional en Recepción y Salida (rama `013-datos-dispositivo`, sin commit)

- **Salida:** la firma del acta de entrega pasa a ser **opcional** (sin firma, `firma` vacía).
- **Recepción:** sección **Firma del cliente (opcional)** en la pestaña de datos; *Firmar* abre una
  ventana con el recuadro. Va como PNG base64 en el campo nuevo **`firma`** de
  `GuardaRecepcionNuevo` (45 campos). **Falta que el backend confirme que lo lee.**
- La vista previa del JSON y la traza muestran solo el largo de la firma.

### 30/11/2026 — Spec 014: acta de entrega con la firma del cliente (rama `013-datos-dispositivo`, sin commit)

- Salida › *Generar Salida* abre **Acta de Entrega**: PDF de `RutaDocumentoFirma` tipo **REVEH**
  (`orden` sin "OS", `vehiculo` = código) y recuadro para la **firma del cliente**. Sin firma no
  sigue. Con firma: la confirmación de Android y `GenerarEntregaVehiculo` con `firma` = PNG base64.
- El acta de recepción (RECEP, Chequeo) también envía `orden` sin "OS".
- Tras generar la salida, la búsqueda se vuelve a consultar (antes la OS seguía en la lista).
- **Riesgo:** la firma va en la URL de un GET; si el servidor limita el largo, fallará.
- **Pendiente:** la firma de la Recepción; los contratos no tienen ruta ni campo para ella.
- Pruebas: 317/317.

### 30/11/2026 — Salida: `GenerarEntregaVehiculo` con `orden` sin "OS" (rama `013-datos-dispositivo`, sin commit)

- Pedido del usuario: `orden` = `ORDENET` (`1025141933`), no `OS1025141933`. La auditoría
  `ActualizarOrden` (SAL) sigue con "OS…", como su cuerpo.

### 30/11/2026 — Chequeo: *Finalizar* ya no envía `ActualizarOrden` (rama `013-datos-dispositivo`, sin commit)

- Pedido del usuario: al pulsar *Finalizar chequeo* (Grabatrabajos) no se llama a
  `ActualizarOrden`. Recepción del técnico, Novedad, Motivo y Fotos siguen enviando CHE.
- También se quitó la ventana "¿Desea asignar dispositivo a orden?" del switch de Dispositivo
  (el original no la tenía); asigna directo si la Ubicación está escrita.

### 30/11/2026 — Chequeo: Dispositivo como Android y Ordenes sin Datos Correctos (rama `013-datos-dispositivo`, sin commit)

- Código Android enviado al usuario (`cmbdispositivos`, `cmbordenes`, `SwDispositivo`):
  - **Dispositivo:** solo se elige la **Orden** ("Seleccione"; solo las O/T con dispositivo); su
    **dispositivo se muestra, no se elige** (la O/T manda, pedido del usuario). Tipo por el
    **prefijo** (LOJ 001, MON 002, SIM 003 sin datos). Switch **Datos Correctos**: exige dispositivo, orden y
    Ubicación ("Debe ingresar la ubicación.") y asigna el dispositivo, su estado y la Ubicación a
    esa O/T y bloquea la Ubicación. Sin ventana "¿Desea asignar dispositivo a orden?" (se quitó: el
    original no la tenía).
  - **Ordenes:** sin Datos Correctos. *Finalizar* exige el switch de Dispositivo en cada O/T que
    trae dispositivo en la opción 2.
  - **Respuesta** fuera de Dispositivo otra vez (pedido del usuario: Serie, Unidad, Modelo, Vid, Ip,
    Sim Card, Ubicación, Servidor, Firmware, Script, APN).
  - Porcentaje: 3 puntos de la OS + 2 por O/T (comentario, estado) + 1 por O/T con dispositivo.
- Pruebas: 313/313.

### 30/11/2026 — Chequeo › Ordenes: todas las O/T a la vista (rama `013-datos-dispositivo`, sin commit)

- Cambio urgente del usuario: en **Ordenes** salen **todas** las O/T de la OS, una debajo de otra y
  separadas por una línea; **sin combo** para elegir. Cada bloque tiene su Datos Correctos, Estado
  y Comentario. Dispositivo conserva su combo "Orden" (cada O/T con su dispositivo).
- Finalizar no cambia: exige Datos Correctos en todas y graba un Grabatrabajos por O/T.

### 30/11/2026 — Vuelve la entrada "Original" de Chequeo (rama `013-datos-dispositivo`, sin commit)

- Pedido del usuario antes de un cambio urgente: las pantallas originales de Chequeo. Se recrean
  igual que el 27/11 (`lib/screens/chequeo_original/` desde `aa6d17f`, solo datos de ejemplo,
  entrada "Original" después de *Chequeos*; prueba `test/chequeo_original_test.dart`).

### 30/11/2026 — Calidad › Supervisor: parámetros repetidos con varias O/T (rama `013-datos-dispositivo`, sin commit)

- OS1025141933 (3 O/T: 172714 VENT HMONITOREO DISPOSITIVO, 172715 RELAY 12VTS. 30AMP, 172716 HOME
  SERVICE): `ConsultarDatosControlNetsuite` opción 2 devolvió **30 filas**, los mismos 10
  parámetros por item. La pantalla los mostraba seguidos y "001" salía 3 veces.
- Decisión del usuario: si se repiten, **una misma respuesta para las 3**. "Calificar Productos"
  muestra cada parámetro una vez (`ControlCalidadMapper.porParametro`, por `secuencial`) y la
  calificación se copia a todos sus items; `listadocalificar` sigue con uno por item
  (`001-5915,001-760,001-2024`). Pruebas: 311/311.

### 30/11/2026 — Spec 013: Dispositivo como Android (rama `013-datos-dispositivo`, sin commit)

- `012-actualizar-orden` se pasó a `main` (fast-forward a `2dde295`); el hook copió 29 archivos a
  v2 (sin commit allá). La 013 sale de ahí.
- Comparación con `poblar_datos_dispositivo` de Android (código enviado al usuario):
  - **Respuesta** vuelve: en 001 después de Activación y en 002 (la de la SIM) después de Firmware.
  - **Estado:** lo decide la primera acción conocida de **todas** las O/T, como Android (con el
    chequeo por OS se usaba la de la O/T elegida).
  - **Ubicación** sin cambios (decisión del usuario): editable, numérica y obligatoria en todos los
    tipos; Android solo la edita en 001.
  - No se copia (el API no lo permite): `control` = "R" con combo de SIM y `SwDispositivo`.
- Pruebas: 310/310.

### 30/11/2026 — `ActualizarOrden` probado en Desa (tablet)

- *Grabar* en la recepción del técnico (OS1025141933, id 3469646) envió dos veces `estado` CHE:
  **HTTP 200** en 40 s y 6 s, respuesta `{"results":{"id":"3469646","orden":"OS1025141933","estado":"11","mensaje":"Modificado........"}}`.
  El usuario no espera: va en segundo plano.
- Pendiente: confirmar con el backend que `estado` "11" corresponde a CHE.

### 27/11/2026 — Chequeo por O/Servicio (rama `012-actualizar-orden`, sin commit)

- Pedido del usuario (urgente): el chequeo es **general por OS**, con todas sus O/T.
  - Título **"Chequeo · OS…"** (también "Recepción de Taller · OS…").
  - Tocar cualquier O/T de la tarjeta abre el chequeo de **toda la OS** con las O/T de esa OS en la
    lista del técnico; la tocada queda elegida.
  - Pestaña **Ordenes:** "Orden Trabajo" es un **combo con las N O/T**; Producto, Tipo, Datos
    Correctos, Dispositivo, Estado y Comentario son de la elegida y cada O/T guarda lo suyo.
  - **Finalizar** exige "Datos Correctos" en todas las O/T y graba **un Grabatrabajos por O/T**, en
    orden. Si una falla se corta ahí; las ya grabadas no se reenvían al volver a Finalizar.
  - Al volver, la lista verifica que **todas** las O/T ya no aparezcan.
  - **Dispositivo también por O/T** (pedido del usuario): "Orden" es el mismo combo que en Ordenes y
    cada O/T tiene su dispositivo (el de su fila de la opción 2 o el primero de la orden), su estado,
    su Ubicación y la regla de Android según **su** acción. La opción 5 se pide una vez por
    dispositivo al cargar. Cada Grabatrabajos lleva lo de su O/T.
  - **Porcentaje por O/T:** 3 puntos de la OS (vehículo, cliente, fotos subidas) + 3 por O/T (Datos
    Correctos, comentario, estado FINALIZADO/INSTALADO).
- Código: `ChequeoOt` en `chequeo_form_state.dart`; `DetalleChequeo.trabajos` (todas las filas de
  `ConsultaOrdenes` opción 2) y `AccionTrabajo.ot`. Pruebas: 307/307.

### 27/11/2026 — Chequeo conectado contra el original, pestaña por pestaña (sin commit)

- **Vehículo:** se quitó el campo **Año** (no estaba en el original). Se **quedan** (decisión del
  usuario, 30/11): Latitud/Longitud "Leyendo GPS…"/"Sin ubicación", barra de carga con Reintentar y
  *Finalizar* desactivado con el texto de lo que falta.
- **Cliente:** mismos campos que el original; no se cambió nada.
- **Dispositivo:** se quitó **Respuesta** (LoJack y Rastreo; no estaba en el original). La
  **Ubicación** ahora la escribe el técnico en todos los tipos (solo números, viene llena con la del
  servidor), es **obligatoria** para finalizar si hay dispositivo y va en `ubicacion` de
  Grabatrabajos. Siguen las reglas de Android (combo Estado, LoJack sin Vid/Ip…).
- **Ordenes:** se quitaron **Estado O/T, Grupo, Observaciones, Novedades y Fecha trabajo** (no
  estaban en el original). El mapper los sigue leyendo de `ConsultaOrdenes` opción 2.
- **Servicios e Imagen:** se quedan como están ("Sin servicios para esta orden." y el botón *Enviar
  fotos*, sin el cual las fotos no llegan al servidor).
- **Motivo (30/11):** el usuario decide **dejarlo como está**: campo **Comentario** (va en `id2`),
  sección **Historial de incidencias** y el 🗑 (solo quita de la pantalla; en el servidor queda).
- Pruebas: 306/306.

### 27/11/2026 — Chequeo original con datos de ejemplo como pantalla extra (rama `012-actualizar-orden`, sin commit)

- Pedido del usuario: ver la pantalla original de Chequeo con los datos del mock, sin quitar la
  conectada. Nueva entrada **"Original"** en la barra, justo después de *Chequeos*, para quien tiene
  Chequeo (`AppSections.chequeoOriginal`, agregada en `MainShell`; `forIds` no cambia).
- Código: copia de las 3 pantallas y del estado del commit `aa6d17f` en
  `lib/screens/chequeo_original/`. Únicos ajustes: usa siempre `MockTallerRepository` (nunca el
  API, no graba nada), el catálogo de Motivo va dentro de la copia (ya no existe en `AppCatalogs`)
  y la búsqueda inicial corre después del primer dibujo (en `initState` daba error de foco en
  debug).
- Pruebas: `test/chequeo_original_test.dart` → 304/304.
- **Eliminada el mismo día** a pedido del usuario, tras revisar la pantalla conectada pestaña por
  pestaña (carpeta, prueba y entrada de la barra borradas; nunca tuvo commit). El original sigue en
  `git show aa6d17f:lib/screens/chequeo/<archivo>`.

### 27/11/2026 — Recepción: Observaciones vacías con valores por defecto (rama `012-actualizar-orden`, sin commit)

- Si quedan vacíos, `GuardaRecepcionNuevo` envía `odometro`, `combustible`, `llave` y `control` =
  `0`, y `fecha` (`dd-MM-yyyy`) y `hora` (`HH:mm`) = las del **teléfono al pulsar Guardar**. Lo
  escrito por el usuario se envía tal cual. En pantalla los campos siguen vacíos. Pedido del
  usuario (spec 004, T018).
- Si el reloj del teléfono está mal, se envía esa fecha y hora.
- Pruebas: 302/302.

### 27/11/2026 — Spec 012: auditoría `ActualizarOrden` (rama `012-actualizar-orden`, sin commit)

- Tras cada guardado que sale bien, la tablet envía `POST /ActualizarOrden` con `subsidiaria`,
  `ordenid` (id de la OS), `orden` ("OS…"), `estado` y `accion` = "orden". Pedido del usuario
  ("nos sirve para una auditoría").
- Estados: REC (Recepción), ASG (Asignación, una por OS), CHE (recepción del técnico, Novedad,
  Motivo, fotos + correo y Finalizar), SAL (Generar Salida), TEC (fotos del técnico de Calidad),
  CCS (Aprobar del supervisor), EJC (ejecutar comando).
- **Decisiones:** en segundo plano y sin mensajes; no lanza; **fuera del circuit breaker**
  (`usarBreaker: false` en `ApiClient`/`ApiTaller`) para que una falla de esta ruta no bloquee los
  guardados; sin cola: sin conexión en ese momento el registro se pierde.
- Pruebas: `test/actualizar_orden_test.dart` → 301/301. Instalada en la tablet `R9YT90FGGAZ`
  (Desa con `MODO_DEBUG`, sin subir la versión de entrega).
- **Pendiente:** probar en Desa y ver qué responde `ActualizarOrden` (no se pudo leer el Swagger).

### 25/11/2026 — APK 0.1.1+10 (de `d41bf3a`)

- En `build/app/outputs/flutter-apk/`: `HunterTaller-0.1.1+10-Desa.apk` y
  `HunterTaller-0.1.1+10-Desa-DEBUG.apk`; símbolos en `build/symbols/0.1.1+10-desa|-debug`. URL de
  Desa verificada en las dos. La Prod +10 no se generó (el usuario pidió solo la Desa en modo
  debug).
- Desa-DEBUG +10 instalada en el A56 con `adb install -r -d` (tenía +38 de desarrollo).
- Siguen en `flutter-apk` las +38 mal numeradas (sin el arreglo del `email`).

### 25/11/2026 — Versión de entrega, agente `generar-apk` y email de pruebas (`d41bf3a`)

- **Versión de entrega:** el `+N` de `pubspec.yaml` es el de las APK entregadas y sube **uno** cada
  vez que el usuario pide generar las APK (+9 → **+10**). Las instalaciones de desarrollo en el A56
  y el A24 no suben la versión; como esos celulares tienen +36…+39 (versiones de desarrollo), se
  instala con `adb install -r -d`.
- Se generaron por error como +38 (numeración de desarrollo): `HunterTaller-0.1.1+38-Desa.apk`
  (`MODO_DEBUG` false), `-Desa-DEBUG.apk` (true) y `-Prod.apk`; símbolos en
  `build/symbols/0.1.1+38-desa|-debug|-prod`. URL verificada dentro de cada APK.
- Nuevo agente `.claude/agents/generar-apk.md`: compila las que se pidan con esos nombres, no edita
  código ni `config/`, no compila si hay cambios sin commit en el código y verifica la URL de cada
  APK. Sube la versión o instala en un celular solo si se lo piden.
- Aviso: `config/produ.json` usa el mismo usuario de servicio que Desa (`WSNETSUITE`).
- Corrección: con `MODO_DEBUG`, **`email` y `correo`** van a `daristega@carsegsa.com`;
  antes solo `correo` (el usuario vio en el JSON de Desa el email del cliente).

### 25/11/2026 — Recepción: `tecnico` y `correo` de pruebas en GuardaRecepcionNuevo (v0.1.1+38)

- `GuardaRecepcionNuevo` lleva `tecnico` con el usuario del login en **mayúsculas** (`halay` →
  `HALAY`); va al final del DTO (44 campos). Pedido del taller.
- Con `MODO_DEBUG`, `correo` va a `daristega@carsegsa.com` (`AppConfig.correoDebug`) para que las
  pruebas no escriban al cliente; `email` sigue con lo del formulario. Sin modo debug no cambia.
- No se pudo releer el Swagger para ver si el backend ya lo declara; falta confirmarlo con un
  guardado real (spec 004, T016).

### 25/11/2026 — Commit `7d1c361` (v0.1.1+36): limpieza, contratos, bitácora y README

- **Comentarios:** limpieza en los 61 archivos de `lib/`. Solo cambiaron comentarios (verificado
  con el diff y `flutter analyze`): sin referencias a specs, HU/FR, fechas ni "pedido del usuario";
  quedan los porqués puntuales. El historial que tenían está arriba, en "Por qué el código es así".
- **Código sin uso borrado:** pantalla de traza, copias con mock (`lib/screens/demo/`),
  `DatoMock`, color `mock`, comandos de ejemplo, registro en memoria de la traza y partes de
  `ControlCalidadState`. Queda sin uso `AppCatalogs` (catálogos de ejemplo cargados al iniciar):
  revisar con el agente auditor.
- **Specs:** cada carpeta tiene `spec.md`, `tasks.md` y `contracts/`. Se borraron `plan.md`,
  casos y datos de prueba, trazas e informe de revisión (en git, commit `ca3357f`). La spec de
  Calidad y Salida pasó de 009 a **011** (el 009 ya era `009-recepcion-tecnico-pdf`) y tiene su
  `tasks.md`.
- **Contratos:** se mantienen los de 001–007 y se crearon los que faltaban (008, 009, 010 y 011),
  enlazados desde cada `spec.md`. Los 11 se validaron con el paquete `yaml` de Dart (estructura y
  `$ref`); no se llamó al API. Puntos sin confirmar: respuestas de `GrabaIncidencia`,
  `EnviarEmailFoto` y `Grabatrabajos` cuando sale bien; `usuario` de `RecepcionDocumentoTecnico`
  (el código envía el código Netsuite del técnico y no hay un 200 registrado con ese valor);
  `IncidenciaResp` ahora trae `respuesta[]` en el Swagger.
- **README:** sección 6 con las rutas por pantalla y la línea donde se llama cada una; Calidad y
  Salida descritas en 5.5 y 5.6; spec 011 en la tabla; pendientes actualizados.
- **Agentes del proyecto** (`.claude/agents/`): `auditor` (revisa lógica, reglas del usuario y
  coherencia con las specs; solo lectura) y `rendimiento` (tiempos del API medidos en el celular,
  llamadas en serie, reconstrucciones; solo lectura).
- Se creó esta bitácora.

### 25/11/2026 — Commit `ca3357f` (v0.1.1+35)

- Calidad y Salida conectadas al API; Salida con Fecha Final fija en hoy y sin desborde en
  horizontal; al Aprobar se limpia la pantalla; sin íconos de traza ni pantallas originales.
- 289/289 pruebas. Instalado en el A24.
