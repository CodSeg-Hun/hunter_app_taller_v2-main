# Histórico de especificaciones — Hunter Demo

Bitácora para estar al tanto de **qué se especificó, qué se decidió y en qué estado está** cada
funcionalidad. Se trabaja con *Spec-Driven Development* (SDD): primero la especificación, después el
código.

- **Qué se pidió y por qué** → `specs/NNN-nombre/spec.md`
- **Avance paso a paso** → `tasks.md`
- **Contrato con el backend** → `contracts/*.openapi.yaml`
- **Desde el 25/11/2026** cada spec tiene `spec.md`, `tasks.md` y su `contracts/`; los `plan.md` y casos de prueba se eliminaron (en git, commit `ca3357f`). El control diario va en [`../BITACORA.md`](../BITACORA.md).
- **Cambios de código por versión** → [`CAMBIOS.md`](../CAMBIOS.md)
- **Bitácora de decisiones** → este archivo

## Estado actual

| Spec | Funcionalidad | Rama | Estado | Bloqueo | Última actualización |
|---|---|---|---|---|---|
| [001](001-login-https/spec.md) | Login contra ApiTaller con pantallas por rol | `roles-dinamicos` | En validación: 22/27 tareas · commit `7997e3b` + cambios sin commit | **Alcance A3:** definir pantallas por rol; bug de clave en `LoginTaller` | 15/10/2026 |
| [002](002-recepcion-api/spec.md) | Sesión global, token en caché y Recepción contra `ConsultaRecepcion` | `logs-dispositivo` | En validación: 13/16 tareas · con commit; falta validar en el celular (T014, T015) | Preguntas 1–4 (criterios combinados, C/V, respuesta vacía, listado inicial) | 19/10/2026 |
| [003](003-recepcion-accesorios/spec.md) | Novedad Comercial desde la OS y Accesorios desde `ConsultaAccesorio` | `logs-dispositivo` | Hecho: revisado en Chrome · sin commit | Preguntas 1–4 (`opcion=20`, editable, orden, parámetros extra) | 20/10/2026 |
| [004](004-guardar-recepcion/spec.md) | Guardar la recepción (`POST /GuardaRecepcionNuevo`) con vista previa del JSON | `logs-dispositivo` | Hecho: envío real OK · commit `9c37397` | `novedadA` por confirmar | 21/10/2026 |
| [005](005-fotos-recepcion/spec.md) | Fotos de la recepción y envío en segundo plano con cola persistente (v2) | `logs-dispositivo` | En validación: v2 implementada (128/128) · sin commit | Probar en el A24 con datos móviles; preguntas 3, 5–8 | 21/10/2026 |
| [006](006-asignacion-tecnico/spec.md) | Asignación de Técnico: combos (`ConsultatecnicoAsignar`), lista (`ConsultaSupervisor`) y guardado (`GuardartecnicoAsignadoSysHunter`) | `006-asignacion-tecnico` | En curso: 9/13 tareas · consulta implementada · falta revisión en Chrome · commit `0e5bf6d` | Guardado: preguntas 1–3 (`opcion`, campos Netsuite, comentario); taller 0 vacío (pregunta 4) | 27/10/2026 |
| [007](007-chequeo-consultas/spec.md) | Chequeo (Chequeos y Novedad): `ConsultaData`, técnico por rol (opción 2), `ConsultaSupervisor` y catálogo `ConsultasGeneralesNetsuite` | `006-asignacion-tecnico` | En curso: 10/11 tareas · consultas implementadas · 18 OS de prueba (`casos-prueba.md`) · falta revisión en Chrome · con commit | `tecnico=0` (TODOS) vacío en `ConsultaData` (pregunta 8); código técnico = `UsuarioNet` (pregunta 1); guardado en otra spec | 27/10/2026 |
| [011](011-control-calidad-salida/spec.md) | Control de Calidad y Salida: `ConsultaRecepcionGeneral` (8/9), `GenerarEntregaVehiculo`, `ConsultarDatosControl[Netsuite]`, `GuardarCabecera`, `ConsultarComando`/`EjecutarComando` | `control-de-calidad` | En validación: todo conectado · 289 pruebas · v0.1.1+35 · commit `ca3357f` | Backend: foto en MAYÚSCULAS, 3S responde 400, conteos 9≠8, `GuardarCabecera` 500 | 25/11/2026 |
| [012](012-actualizar-orden/spec.md) | Auditoría: `POST /ActualizarOrden` tras cada guardado (REC, ASG, CHE, SAL, TEC, EJC, CCS) | `012-actualizar-orden` | Implementada: 301 pruebas · sin commit · falta probar en Desa | Respuesta de `ActualizarOrden` sin confirmar | 27/11/2026 |
| [013](013-datos-dispositivo/spec.md) | Pestaña Dispositivo del Chequeo como Android `poblar_datos_dispositivo` (Respuesta por tipo, Estado por la primera acción de todas las O/T) | `013-datos-dispositivo` | Implementada: 310 pruebas · sin commit | `control` = "R" y `SwDispositivo` no se pueden copiar (el API no los envía) | 30/11/2026 |
| [014](014-acta-entrega-firma/spec.md) | Acta de recepción y de entrega con la firma del cliente (`GenerarDocumentoPdf` RECEP/REVEH; `GenerarEntregaVehiculo` con `envio` N) | `013-datos-dispositivo` | Implementada y probada en Desa: 327 pruebas | `sucursal` en Salida; cuál PDF de entrega vale (`…_OS_…` o `…_OS_OS…`) | 01/12/2026 |
| [999](999-pruebas-estres-unitarias/spec.md) | Pruebas de estrés (API) y unitarias (cobertura), rendimiento en el A24 | — | **Backlog: al final de todo** | Autorización de ApiTaller; carga esperada; umbrales | 20/10/2026 |

Estados: `Borrador` → `En curso` → `En validación` → `Cerrada` (integrada a `main`).

## Bitácora

Lo más reciente arriba. Cada entrada: qué pasó, decisión tomada y quién debe actuar.

### 24–25/11/2026 — 011 · Calidad completa, reglas de pantalla y revisión contra el original

- RESTlet `HU_EC_RS_PR_CALIDAD.js` y código Android del supervisor/comandos: Calidad conectada
  (NetSuite 3 → 1 y 2; 3S `ConsultarDatosControl` 1, 2, 5; `ConsultarComando` opción 2;
  `GuardarCabecera`; `EjecutarComando` real). Foto del técnico con el **id de la orden**.
- **Decisiones del usuario:** pantallas con la **misma estructura que el original** (rehecha
  Calidad el 24/11); **sin datos de mock** en pantallas conectadas; **mensajes simples** (sin HTTP,
  JSON ni rutas); combo solo BUENO/MALO y todo empieza en "Seleccione"; lógica de control de Android
  en Supervisor; Entrega como Android (un comando por toque) y **sin "Registrar entrega"** (opción B
  documentada); al Aprobar bien, la pantalla se limpia.
- Salida: S1–S3 revertidos; Fecha Inicio libre y **Fecha Final fija en hoy**; en horizontal la
  pantalla se desplaza (A24: "Bottom overflowed by 43 pixels"). Ya hay OS en Control
  (OS1025141924, `TIPO` "CONTROL CALIDAD", `CODTP` 3).
- Revisión de todas las pantallas contra `aa6d17f`: `revision-pantallas-vs-original.md`, en git, commit `ca3357f` (A1–A13
  pendientes de decisión del usuario).
- Íconos de "Traza del API" y "Pantallas originales (mock)" **quitados** de la barra (25/11).
- Pendiente backend: foto CDC vuelve en MAYÚSCULAS; `ConsultarDatosControl` 1 y 5 pasaron a 400;
  opción 9 ≠ opción 8; `GuardarCabecera` 500.

### 23/11/2026 — 011 (antes 009) · Calidad y Salida vuelven; Salida contra el API

- Rama `control-de-calidad`: Calidad y Salida visibles otra vez. Recepción muestra la O/Trabajo y
  la descripción del producto (`item` de `ConsultaRecepcion`; el código numérico no viene).
- Salida: lista `ConsultaRecepcionGeneral` opción 8, contadores opción 9 y acta
  `GenerarEntregaVehiculo` (solo en Control, mensaje de Android). **Decisión del usuario:** todas las
  llamadas llevan `subsidiaria`; `usuario` = `usuarioId`. Nueva etapa Aprobación.
- No hay OS en Control en Desa en 2026: falta ver el `TIPO` real y la respuesta del acta.
- Calidad: el RESTlet `HU_EC_RS_PR_CALIDAD.js` explica el vacío (solo O/T chequeadas, no LoJack).
  Con OS1025141809 se conectaron Técnico (búsqueda + fotos CDC) y Supervisor (10 parámetros +
  `GuardarCabecera` con vista previa; no probado porque escribe). Ejecutar comando: solo traza.
- `ConsultaRecepcionGeneral` opción 8 sin datos responde `{"results":}` (JSON inválido): la app lo
  toma como lista vacía. Reportar al backend.

### 11/11/2026 — Segunda auditoría (agente) y correcciones

- Revisó las correcciones anteriores: correctas. Encontró 1 Media (introducida en la corrección) y
  4 Bajas. **Corregidas todas:** en la recepción del técnico, Limpiar, el texto y Con/Sin novedad
  quedan bloqueados mientras se envía (antes *Continuar al chequeo* fallaba por null) y tocar el campo
  ya no vuelve a *Grabar* (solo si cambia el texto); en Asignación, *Cancelar* en la vista previa
  conserva lo marcado; la ventana de envío de Recepción atrapa también `Error`; en Chequeo, Novedad y
  Asignación una búsqueda vieja que llega tarde ya no pisa a la nueva. Pruebas nuevas en
  `test/chequeo_recepcion_screen_test.dart`. Versión 0.1.1+6.
- Sigue pendiente el Alto de la verificación tras *Finalizar*.

### 11/11/2026 — 008 · Auditoría de errores (agente) y correcciones Media/Baja

- Auditoría de toda la app (solo lectura): 228/228 pruebas; sin errores en Recepción, Asignación,
  red/token, GPS ni configuración. 1 hallazgo Alto (pendiente), 2 Medios y 5 Bajos.
- **Corregidos:** Novedad reinicia combo y observación en cada búsqueda (clave con revisión);
  recepción del técnico solo ofrece *Continuar al chequeo* si el comentario se grabó, bloquea Atrás
  al enviar y no reenvía el mismo comentario (*Grabar* → *Continuar al chequeo*); sub-pestañas
  Chequeos/Novedad conservan estado (`IndexedStack`, Novedad se construye al visitarla);
  `ChequeoFormState`/`AsignacionState` no notifican tras `dispose`; la ventana de envío de Recepción
  atrapa cualquier error; nombre visible del APK «Hunter Taller». Versión 0.1.1+5.
- **Decisión del usuario:** coordenadas de Grabatrabajos quedan normales (`latitud: latitud`).
- **Pendiente (Alto):** la verificación tras *Finalizar* puede decir «No se chequeó correctamente»
  aunque el servidor grabó (re-consulta falla o la O/T sigue listada) → riesgo de grabar dos veces.
  Falta confirmar con el API si `ConsultaData` deja de listar la O/T grabada. `applicationId` sigue
  siendo `com.example.hunter_demo` (cambiarlo obliga a reinstalar: decisión del usuario).

### 09/11/2026 — 008 · Guardado del chequeo, fotos, Motivo y Dispositivo

- Netsuite rechazó `idtecnico` 1617 (usuarioId) en `custrecord_ht_ot_tecnicoasignacion`. **Decisión:**
  `idtecnico` = técnico de la O/T (código de Netsuite; si no tiene, `UsuarioNet`), `idsupervisor` =
  `UsuarioNet` si graba un supervisor; lo mismo en `RecepcionDocumentoTecnico.usuario`.
- Grabatrabajos: `ubicacion` del dispositivo (editable en tipo 001), comentario de la O/T si no se
  escribe, timeout 120 s. *Finalizar chequeo* deshabilitado sin vehículo/cliente; al grabar se limpia
  la búsqueda.
- **Fotos del chequeo (código Android del usuario):** una llamada por foto a `ImagentoServer` (origen
  `CHE`) y luego `EnviarEmailFoto`. El backend pasó `ImagentoServer` de GET a **POST** (`FotoDTO`).
  Usuario = `UsuarioNet`; subsidiaria = la del login.
- **Motivo:** catálogo real (opción 6) + caja Comentario que va en `id2` de `GrabaIncidencia`.
- **Dispositivo:** lógica de `poblar_datos_dispositivo` (tipo 001 LoJack / 002 rastreo; Estado según
  `accion` de la opción 2). OT0000172580 = tipo 001, accion 001 → Estado bloqueado.
- `ConsultarIncidencias` de la OS 3465123 devolvió `{}`: el historial queda vacío.
- Calidad y Salida **ocultas** (comentadas en `app_sections.dart`). Versión `0.1.1+3` y línea
  *Compilada* (`--dart-define=COMPILADO`).
- **Revisión senior de Flutter** (14 hallazgos): corregidos fotos por referencia y de solo lectura
  al subir, botón que siempre se libera, sin Atrás durante envíos, Ubicación al cambiar de
  dispositivo, aviso de fotos sin subir, base64 una sola vez, reintento solo del catálogo, código
  del catálogo de ejemplo eliminado. **Decisión del usuario:** Vid/Ip quedan como están (nota T021).
- Pendiente: Vid/Ip (T021), `control == "R"`, combo de SIM, nombre real de `entregaDirecta`.

### 27/10/2026 — 007 · Chequeo: consultas y regla técnico/supervisor

- El usuario compartió el código Android de Chequeo: Chequeos con `ConsultaData` (OS **sin** `OS`),
  Novedad con `ConsultaSupervisor` (opción 7) y catálogo `ConsultasGeneralesNetsuite("6")`.
- **Decisión del usuario:** el técnico solo ve sus O/T; el supervisor ve las suyas por defecto y puede
  elegir otro técnico o TODOS (combo `ConsultatecnicoAsignar` opción 2).
- Prueba real con OS1025141883 (técnico 2620): `ConsultaData` responde con la forma de
  `ConsultaSupervisor`; OS con o sin `OS`; **`tecnico=0` devuelve vacío**. Código técnico = `UsuarioNet`.
- Guardar novedad / chequeo: **en espera**, probablemente una spec nueva.
- Spec 006: se agregó el *Mapa de rutas* (dónde se llama cada una y qué falta).
- Búsqueda día a día en Desa (01/01–27/10/2026): 18 OS, **solo 1 sin recepción** (OS1025141913) y 6
  con técnico (asignado **por O/T**). Casos en `casos-prueba.md` y `datos-prueba.txt`.
- **Decisión del usuario:** respetar el esqueleto original (`aa6d17f init`): no crear ventanas ni
  diálogos nuevos; lo no implementado conserva su ventana original y solo cambia el texto del mensaje.
  Tocar una O/T del API abre las pantallas originales del chequeo (sin guardar).

### 27/10/2026 — 006 · Asignación de Técnico: contrato verificado en Desa

- El usuario compartió el código Android: combos con `ConsultatecnicoAsignar` (opción 2, 4, 6, 24),
  lista con `ConsultaSupervisor` (`opcion` 7 normal / 23 recepcionadas) y guardado con
  `GuardartecnicoAsignadoSysHunter`. Solo el supervisor (`super = "S"`) asigna.
- Prueba real (supervisor 1617, OS1025141913): con OS el servidor **ignora fechas y taller**; sin
  OS filtra por fecha y taller (taller 10 OK); **taller 0 (TODOS) devuelve vacío**; `"OS"` sin número
  da error del servidor. Técnicos: 18 del supervisor + opción por defecto (código 0) al final.
- **Pendiente con backend/usuario:** `opcion` del guardado, campos `*Netsuite`, comentario técnico,
  taller 0, convenio. Desa pide `subsidiaria` y producción no.
- No se probó el guardado (escribe).

### 21/10/2026 — 003/004 · Correcciones puntuales

- *Novedad Comercial* se precarga con `consideracion` de `ConsultaRecepcion` (antes `observacion`).
- En `GuardaRecepcionNuevo`, `customer` = identificación (antes `idCliente`).
- Pruebas: 138/138.

### 21/10/2026 — 005 v4 · Envío en línea con animación; máximo 10 fotos

- **Decisión del usuario:** el envío es **en línea** con animación; **sin segundo plano ni
  reintentos**. Se retiró la cola de v2/v3 (`ColaEnvios`, almacenes, indicador, `path_provider`).
- Ventana "Enviando recepción": barra de avance y pasos (foto 1…N, guardando) con su estado. Cada
  foto una vez, se esperan todas las respuestas y luego `GuardaRecepcionNuevo`. Si falla el guardado,
  el usuario sigue en el formulario: "sin conexión" o "puede haberse registrado; revisa antes de
  volver a enviar". Un nuevo *Enviar* no repite fotos confirmadas.
- **Máximo 10 fotos** (mínimo 3). Comentario de la foto i → `novedadA`…`novedadJ`. Las Novedades de
  Accesorios se juntan en `novedad` ("… | Accesorios: …").
- Pruebas: 138/138.

### 21/10/2026 — 005 v3 · Un intento por foto y sin reintentos ambiguos

- Logs del A24 con la traza de API: `ConsultaRecepcion` alterna entre `[]` y la OS para la misma OS ya
  registrada (no es fiable); `GuardaRecepcionNuevo` responde **500 con cuerpo vacío**.
- **Decisión del usuario:** por cada foto, un solo POST; con N fotos se esperan las N respuestas (éxito o
  error) y luego `GuardaRecepcionNuevo`. Fotos con error: advertencia y *Reintentar* manual. Se **quita**
  la verificación con `ConsultaRecepcion`.
- **Decisión:** un guardado ambiguo (timeout, 5xx) queda **"Por confirmar"** sin reintento automático,
  con *Reintentar* y *Ya está registrada*. Solo lo que no salió del teléfono (`ApiException.sinEnviar`:
  sin conexión, circuito abierto) se reintenta solo.
- Traza de API (`TrazaApi`): enviado/devuelto por llamada, sin token ni claves; base64 resumido.
- Pendiente con backend: dos usuarios con la misma OS (guardado exclusivo por OS, fotos atadas a la
  recepción, `ConsultaRecepcion` consistente, mensaje claro en lugar de 500 vacío).
- Pruebas: 142/142.

### 21/10/2026 — 005 · Duplicado de la recepción y verificación

- Prueba en el A24: 3 fotos en ~1,3 s; `GuardaRecepcionNuevo` dio **timeout a los 15 s** pero el
  servidor **sí** guardó; el reintento automático creó una **segunda "Recep: OS1025141913"**
  (duplicado confirmado por el usuario).
- Hallazgo (consulta real): una OS recepcionada **deja de aparecer** en `ConsultaRecepcion`.
- **Decisión:** antes de cada guardado se consulta `ConsultaRecepcion`; si la OS ya no aparece, no se
  reenvía ("ya estaba registrada (verificado)"). Si la consulta falla, no se guarda a ciegas. Tras un
  error del guardado se espera al menos 60 s. Timeout del guardado: 90 s (antes 15 s).
- ⚠️ `GET /ImagentoServer` **escribe** (respondió "Imagen guardada" a una consulta): posible imagen
  vacía en la orden 3461846. No usarlo como consulta.
- Pruebas: 136/136. **Pendiente (backend):** confirmar que la señal es fiable, evitar duplicados por
  orden en el servidor y una consulta para saber si una foto ya está guardada.

### 21/10/2026 — 005 v2 · Envío en segundo plano

- Pedido del usuario: si las fotos fallan, **advertir sin retrasar la recepción** ("¿puede ser
  asíncrono?"). El backend **necesita las fotos al guardar** (PDF/correo).
- **Decisión (usuario):** todo el envío pasa a segundo plano en el orden correcto —**fotos primero,
  luego `GuardaRecepcionNuevo`**—; límite de 60 s para las fotos; si una no llega, **se guarda sin
  ella** con advertencia y la foto sigue en la cola.
- Cola persistente (`ColaEnvios` + `AlmacenArchivos` con `path_provider`; en web, memoria) que se
  reanuda al abrir la app. Reintentos solo de lo pendiente: 2 inmediatos y luego esperas de 15 s,
  1 min, 5 min, 15 min y 30 min; después "Fallido" con *Reintentar*.
- `enviarFoto` recibe `orden`/`usuario`/`subsidiaria` guardados con el envío (no depende de la sesión).
- UI: *Enviar* responde "Recepción en envío" al instante; avisos no bloqueantes; indicador de
  pendientes en la barra superior con lista y *Reintentar*.
- La prueba de persistencia **destapó una condición de carrera** (un pedido de procesar podía perderse
  si llegaba mientras terminaba otra corrida); corregida.
- Pruebas: 128/128. **Pendiente:** A24 con datos móviles, sin señal y cerrando la app; preguntas 7
  (posible duplicado de la recepción si el guardado da timeout) y 8 (regenerar PDF con fotos tardías).

### 21/10/2026 — 005 · Fotos de la recepción

- Ruta indicada por el usuario: `POST /ImagentoServerRecepcion`, un POST por foto, imagen en base64.
- **Decisión del usuario:** las fotos se envían **antes** de `GuardaRecepcionNuevo`.
- **Prueba real autorizada** (OS 3461846): el servidor acepta **JSON** (no formulario) y responde
  `[{cODIGO:"1", mENSAJE:"Imagen guardada en el servidor"}]` como texto. Tiempos desde la PC:
  100 KB → 21 ms, 400 KB → 405 ms, 1 MB → 1836 ms. Quedaron 4 imágenes de prueba en esa OS.
- **Decisión:** timeout de 60 s por foto (15 s el resto). Un reintento envía solo lo pendiente (fotos
  faltantes y/o la recepción), sin duplicar; si cambian las fotos tras un envío parcial, se reenvían todas.
- Traza de tiempos por foto bajo la nota `HABILITAR SOLO PARA VER TRAZA quitar cuando este en PRODU`.
- Pruebas: 118/118 (14 nuevas). **Pendiente:** medir en el A24 con datos móviles y fotos de cámara.

### 21/10/2026 — 002 v2 · Ajustes de filtros de Recepción

- Pedido del usuario antes de la ruta de fotos: quitar el filtro por placa, habilitar *Buscar* solo con
  Identificación u OS y reiniciar la búsqueda tras recepcionar.
- **Decisión:** el campo *Placa/Serie* queda **comentado** (no borrado) para poder reactivarlo.
- `FilterPanel` acepta `searchEnabled` (las demás pantallas no cambian). Enter en OS sin criterio no busca.
- El mensaje inicial pasa a "Ingresa identificación u OS para buscar.".
- El reinicio tras recepcionar ya existía (spec 004, HU-3, `9c37397`); se reverificó con el flujo sin
  placa. La prueba real del usuario se había hecho en una sesión de Chrome anterior a ese cambio.
- Pruebas: 104/104 (5 nuevas de widget).

### 20/10/2026 — 003 y 004 · Accesorios, Novedad Comercial y guardado de la recepción

- El usuario revisó la app en Chrome y pidió: *Novedad Comercial* como texto con `observacion` de la OS,
  accesorios desde `GET /ConsultaAccesorio` (solo descripción) y que *Finalizar recepción* envíe todo
  a `POST /GuardaRecepcionNuevo`, mostrando antes el JSON.
- **Decisión:** la vista previa del JSON se abre siempre; *Enviar* exige las 3 fotos. Nada se envía sin
  pulsar *Enviar*.
- Mapeo del DTO confirmado con un JSON real del usuario: `cliente` = identificación, `orden` =
  `idOrdenServicio`, `*Net`/`customer` = ids de la OS, `fecha` `dd-MM-yyyy`, `recepcion` = `auditoria`.
- `ApiClient` ahora conserva las respuestas `text/plain` (antes se perdían).
- Tras un guardado exitoso, la búsqueda de Recepción queda limpia; si se sale sin guardar, se conserva.
- Envío real desde la app: **OK** (usuario, 20/10/2026). Pruebas: 99/99 (incluye 7 de widget).
- **Pendiente (usuario):** ruta y formato para enviar las **fotos en base64** (spec 005); confirmar
  `novedadA`; preguntas abiertas de la spec 003.

### 19/10/2026 — 002 · Sesión global, token en caché y Recepción real

- Nuevo requisito del usuario: guardar todo lo que devuelve `LoginTaller` en una sesión global,
  reutilizar el token mientras no venza y mostrar en Recepción lo que devuelve `GET /ConsultaRecepcion`
  en lugar de `MockOrders`.
- Se crea la spec `002-recepcion-api` (3 historias, 11 requisitos funcionales) y el contrato
  `recepcion.openapi.yaml`: parámetros del Swagger (`usuario`, `identificacion`, `placa`, `orden`,
  `subsidiaria`) y respuesta real.
- **Decisión:** el token es de servicio, así que se comparte (`Repositories.apiTaller`). Se renueva
  60 s antes del `exp` del JWT y, ante un 401, se renueva y se reintenta una sola vez.
- **Decisión:** con API, Recepción inicia vacía y pide un criterio (no hay listado general). El resto
  de pantallas siguen con datos de ejemplo.
- **Decisión:** las pruebas usan datos ficticios (los ejemplos reales tienen datos personales).
- Pruebas: 57/57 (32 nuevas, 4 del circuit breaker compartido).
- Se quita `Repositories.api`: enviaba el token de la sesión, que ya no se renueva. Las peticiones
  nuevas deben usar `Repositories.apiTaller`. Instalado en el Samsung A56 y en el A24 (SM-A245M). En vivo: token real con `exp` de 60 min, que se lee y reutiliza.
- **Pendiente (usuario):** agregar `orden` en `config/prueba.json` y probar en el Samsung.
  **Pendiente (backend):** preguntas 1–4 de la spec.

### 15/10/2026 — 001 · Selector de subsidiaria (alcance A5)

- Nuevo requisito del usuario: elegir la subsidiaria en el login (🇪🇨 Ecuador, 🇨🇴 Colombia, 🇵🇪 Perú,
  🇨🇱 Chile, con bandera) y enviarla a `LoginTaller`. Spec, contrato y tareas actualizados (HU-4,
  FR-011).
- **Decisión:** las banderas son emojis (sin imágenes). Ecuador = `2`, tomado de la configuración
  anterior. Colombia, Perú y Chile quedan **sin id**: si se eligen, el login avisa "aún no está
  habilitada" y no envía un código inventado.
- `API_SUBSIDIARIA` sale de la configuración: ahora la elige el usuario.
- Pruebas: 25/25. Paso 1 en vivo OK. **Validado en el Samsung:** el selector muestra las 4 banderas y
  con Ecuador + HALAY se entra a Recepción y Chequeos.
- Ids confirmados por el usuario: **Ecuador 2, Colombia 4, Perú 3, Chile 5**. Las 4 subsidiarias quedan
  habilitadas.

### 15/10/2026 — 001 · Roles validados y alcance pendiente

- El usuario validó el ingreso con usuarios de los roles S, R y V.
- **Alcance A3 (pendiente):** definir con negocio qué pantallas ve cada rol (incluida "Turno"). El
  mapa actual es provisional.
- Token de servicio: el usuario aclara que es temporal y se inhabilita; no requiere rotación.
- Contraseña: se repitió la prueba con un token nuevo. `LoginTaller` con `HALAY` responde `codigo 1 /
  CORRECTO` con `1234`, `clave-errada` y `9999`; solo rechaza la clave vacía (400). **Pendiente de
  reportar al equipo del API.**

### 15/10/2026 — 001 · ✅ Login real funcionando en el Samsung

- `config/desa.json` corregido con el usuario de servicio correcto. La prueba en vivo del paso 1
  obtiene el token.
- APK ARM64 instalado en el Samsung A56 (red 4G): `HALAY` ingresa y ve **Recepción y Chequeos** (rol T).
- Las pantallas aún muestran **datos de ejemplo**: el repositorio del taller todavía no consume el API
  (siguiente spec).

### 15/10/2026 — 001 · Causa del fallo en el Samsung + hallazgo de seguridad

- **Causa:** `config/desa.json` tenía en `API_USUARIO`/`API_CLAVE` las credenciales de un **usuario del
  taller**. Ahí van las de **servicio**: según el token de Swagger, el usuario de servicio es otro
  (rol ADMIN, token de 16 h). Por eso `/Login` respondía 500.
- **Confirmado con Desa:** claves en camelCase; `codigo` "1" = válido y "-1" = "USUARIO INCORRECTO";
  rol en `super` (`T` para el usuario de prueba); `subsidiaria` es opcional; datos vacíos → 400 con
  `messages`.
- La app ahora usa `codigo` como señal de validez y solo envía `subsidiaria` si está configurada.
  Pruebas: 22/22, con respuestas reales.
- ⚠️ **Seguridad (backend):** `LoginTaller` responde "CORRECTO" **con una contraseña errada** (probado
  con el mismo usuario y otra clave). La contraseña no se valida, al menos en Desa. Hay que reportarlo
  al equipo del API antes de producción.
- El token de servicio se pegó en el chat; es temporal y se inhabilita (aclarado por el usuario).

### 15/10/2026 — 001 · Login real en 2 pasos + circuit breaker

- Contrato v2 = API real (`/Login` → token; `/LoginTaller` con Bearer → rol en `Super`). Spec, plan y
  tareas reescritos.
- **Decisión (credenciales):** opción C solo para Desa. Las credenciales de servicio van en
  `config/desa.json` (fuera de git, verificado con `git check-ignore`) y se inyectan con
  `--dart-define-from-file`. Para producción queda pendiente elegir entre A y B.
- **Decisión:** circuit breaker compartido por todo ApiTaller: 3 fallos (red, timeout o 5xx) lo abren
  durante 30 s y luego se permite 1 llamada de prueba. Los 4xx no cuentan.
- **Decisión:** el mapa de roles (S/V todas; R recepción y turno; T recepción, turno y chequeo) vive
  en `RolePermissions`. "Turno" se ignora hasta definirlo.
- **Hallazgo:** `POST /Login` responde **500 con cuerpo vacío**, tanto con las credenciales de
  `config/desa.json` como con unas falsas. Una prueba en vivo anterior lo daba por bueno (falso
  positivo); se corrigió y ahora valida el token de verdad.
- Verificado en el Samsung A56 (ARM64, red 4G): la app llega a Desa y muestra "La app no pudo
  autenticarse con el servicio".
- Pruebas: 21/21 unitarias.
- **Pendiente (usuario):** probar las credenciales de servicio en Swagger; confirmar el campo `Super`,
  `subsidiaria` y qué pantalla es "Turno".

### 15/10/2026 — 001 · Se recibe el API real (ApiTallerDesa)

- Swagger: `https://hunterapi.hunter.com.ec:9444/ApiTallerDesa/swagger/index.html`.
- Flujo real en 2 pasos:
  1. `POST /Login` `{usuarioAPI, passAPI}` → `{Usuario, Token}`: **credenciales de servicio**.
  2. `GET /LoginTaller?usuario&password&subsidiaria` (requiere el Bearer del paso 1; sin token
     responde 401, verificado) → `respuesta[]` de `{Codigo, Nombre, UsuarioId, Mensaje, Super, Taller, Convenio}`.
- El rol llega como código de una letra:
  - `S` (Supervisor) y `V` (Supervisor/Técnico/Recepción): todas las pantallas.
  - `R` (Receptor): Recepción y Turno.
  - `T` (Técnico/Recepción): Recepción, Turno y Chequeo.
- **Riesgo:** si las credenciales de servicio van dentro del APK se pueden extraer, y el token da
  acceso a todo el API (incluido `EjecutarComando` y RedGps).
- **Pendiente (usuario/backend):** decidir cómo se resguardan las credenciales de servicio; qué
  pantalla es "Turno"; en qué campo llega el código de rol; dónde vive el mapa rol → pantallas;
  valor de `subsidiaria`.
- La contraseña del usuario viaja en la query de `GET /LoginTaller` (queda en logs del servidor):
  se recomienda `POST` con body.

### 15/10/2026 — 001 · Se formaliza con SDD

- Se crea la spec `001-login-https`: 3 historias, 10 requisitos funcionales y 5 preguntas abiertas.
- Se redacta el contrato propuesto `auth-login.openapi.yaml`, validado con Redocly (sin errores).
- **Decisión:** el contrato es la fuente de verdad; si el backend responde distinto, primero se
  actualiza el contrato y después el código.
- **Pendiente (usuario/backend):** URL del evento, formato de petición/respuesta y si devuelve
  `pantallas` o solo `rol`.

### 15/10/2026 — 001 · Cliente HTTPS común

- Se crea `ApiClient`, siguiendo la sección 8 del README: HTTPS obligatorio, timeout de 15 s, token `Bearer`
  y errores legibles.
- El login lo usa; `Repositories.api` queda listo para los demás repositorios.
- **Decisión:** `http://` solo se acepta en debug (pruebas locales).
- Pruebas: 12/12.

### 14/10/2026 — 001 · Pantallas por rol (dinámico)

- **Decisión:** el backend envía la lista `pantallas`; la app no tiene reglas de rol en el código.
  Dar o quitar accesos no requiere recompilar.
- **Decisión:** el orden de las pantallas lo fija la app (flujo del taller); ids desconocidos se ignoran.
- Probado en emulador: `tecnico` ve solo Chequeos y Calidad.
- Se trabaja en la rama `roles-dinamicos`. Los cambios previos sin commit de `main` se guardaron en
  `git stash`.

### 14/10/2026 — Base · Corrección de foco en `initState`

- Rama `avance`: se corrige la pantalla roja de Asignación, Chequeos y Salida
  (`FocusManager.instance.primaryFocus?.unfocus()`).
- **Decisión:** se prefiere esta solución sobre la alternativa de `main`, que duplicaba parámetros
  (ver comparación del 14/10).

## Cómo agregar una entrada

1. Nueva funcionalidad: crear `specs/NNN-nombre/` con `spec.md`, `tasks.md` y `contracts/`, y agregar
   una fila en **Estado actual**.
2. Cada avance o decisión: nueva entrada arriba en **Bitácora** con fecha, spec, qué pasó,
   decisión y pendiente.
3. Al integrar a `main`: marcar la spec como `Cerrada` y anotar el commit.
