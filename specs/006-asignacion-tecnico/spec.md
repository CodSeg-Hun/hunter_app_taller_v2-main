# Especificación: Asignación de Técnico contra ApiTaller

| Campo | Valor |
|---|---|
| Id | 006-asignacion-tecnico |
| Rama | `006-asignacion-tecnico` (commit `0e5bf6d`) |
| Estado | Guardado **funcionando** en Desa (05/11/2026); falta confirmar el significado de los CODIGO de respuesta |
| Depende de | [001](../001-login-https/spec.md) (login y rol), [002](../002-recepcion-api/spec.md) (sesión global, `ApiTaller`) |
| Versión | 2 (29/10/2026) |

## Contexto

La pantalla **Asignación de Técnico** (`lib/screens/asignacion/asignacion_screen.dart`) ya tiene
filtros (Fecha Inicio, Fecha Final, Taller, O/Servicio, O/S Recepcionada), la lista agrupada por
O/Servicio, el combo de Técnico por O/Trabajo, *Comentario Técnico*, *Fuera Taller* / *Fuera Ciudad*
y la asignación a *Todas* o a las seleccionadas. Hoy todo sale de datos de ejemplo
(`ApiTallerRepository.fetchWorkOrders` → `datosEjemplo`).

Solo el **supervisor** asigna técnicos: `LoginTaller` devuelve `super = "S"` (rol `S`).

La app Android usa tres métodos (código compartido por el usuario, 27/10/2026):

| Método | Uso en la app Android |
|---|---|
| `ConsultatecnicoAsignar` | Combos: `opcion` 2 (técnicos para filtrar), 4 (técnicos para asignar), 6 (talleres), 24 (convenios). `usuario` = id del usuario que ingresa. |
| `ConsultaSupervisor` | Lista de O/Trabajo: `ordenSuper = "OS" + orden`, `datoTaller` = código del combo, `opcion` = **7** normal / **23** solo recepcionadas (check). |
| `GuardartecnicoAsignadoSysHunter` | Guardar la asignación (POST). |

## Alcance

| # | Elemento | Estado |
|---|---|---|
| A1 | Combos de Taller y Técnico desde `ConsultatecnicoAsignar` | Hecho (falta revisión) |
| A2 | Lista de la pantalla desde `ConsultaSupervisor` (opción 7 / 23) | Hecho (falta revisión) |
| A3 | Guardar la asignación con `GuardartecnicoAsignadoSysHunter` | Hecho con valores provisionales (preguntas 1–3); falta prueba real |

**Fuera de alcance:** `ConsultaData` (Chequeos del técnico), `ConsultasGeneralesNetsuite` (catálogo de
Novedades) y el tab Novedades del técnico (`ConsultaSupervisor` con `opcion=7` y `taller` del
técnico). Van en la [spec 007](../007-chequeo-consultas/spec.md) (Chequeo › Chequeos y Novedad).

## Contrato

Swagger Desa (27/10/2026): todos son `GET` con query de strings y Bearer. Detalle en
[`contracts/asignacion-tecnico.openapi.yaml`](contracts/asignacion-tecnico.openapi.yaml).

### `GET /ConsultatecnicoAsignar` — combos

Parámetros: `opcion`, `usuario` (`usuarioId` de la sesión), `subsidiaria`. Respuesta
`{"respuesta":[{"codigo","descripcion"}]}`.

| `opcion` | Combo | Prueba real (usuario 1617, subsidiaria 2) |
|---|---|---|
| `6` | Taller (filtro) | 7 ítems: GUAYAQUIL EXPRESS (1), QUITO (2), MANTA (4), SANTO DOMINGO (8), GUAYAQUIL VERNAZA (10), GUAYAQUIL VERNAZA (AFUERA) (13), **TODOS LOS TALLERES (0)** |
| `2` | Técnico (filtro) | 18 técnicos + **TODOS LOS TECNICOS (0)** al final |
| `4` | Técnico a asignar (combo por O/Trabajo) | Los mismos 18 + **SIN ASIGNAR (0)** al final |
| `24` | Convenio | CONVENIO ICESA (025) — uso por confirmar (pregunta 5) |

> Con `usuario=0` las opciones 2 y 4 solo devuelven la opción por defecto: **la lista de técnicos
> depende del supervisor**. Las descripciones pueden traer espacios al final (`"ANGIE VELEZ "`):
> recortar al mostrar.

### `GET /ConsultaSupervisor` — lista de la pantalla

| Parámetro | Valor | Origen |
|---|---|---|
| `fechaini` | `dd/MM/yyyy` | Filtro Fecha Inicio |
| `fechafin` | `dd/MM/yyyy` | Filtro Fecha Final |
| `ordenServicio` | `"OS" + número`, o `"0"` si está vacío | Filtro O/Servicio |
| `opcion` | `7` normal · `23` con *O/S Recepcionada* marcado | Check |
| `taller` | Código del combo Taller | Filtro Taller |
| `usuario` | **`UsuarioNet`** del login (2650 para PNAVAR), no `usuarioId`. Android `datoTecnico // usuario` (confirmado 05/11/2026) | Sesión |
| `subsidiaria` | `subsidiaria.codigo` | Sesión |

Respuesta: `{"results":[…]}`, **una fila por O/Trabajo** (se agrupa por `ordenservicio`). Fila real
(OS1025141913, 27/10/2026; datos del cliente omitidos):

```json
{
  "idVehiculo": "645107", "idOrdenServicio": "3461846", "estadoOT": "V - VENTAS",
  "ordenservicio": "OS1025141913", "idCliente": "…", "identificacion": "…", "cliente": "…",
  "idOrdenTrabajo": "172551", "ordenTrabajo": "OT0000172551",
  "tipoTrabajo": "001 - INST. DISPOSITIVO", "codigoVehiculo": "645107",
  "vehiculo": "PLC.:GSQ-5981 MOT.:… CHA.:… MAR.:KIA TIP.:SEDAN MOD.:RIO R LX … COL.",
  "idTurno": "1304034", "turno": "MAM", "horaTurno": "16:30", "fecha": "19 OCTUBRE 2026",
  "idTaller": "10", "Taller": "GUAYAQUIL VERNAZA", "ciudad": "Guayaquil",
  "producto": "IHL - VENT HUNTER RASTREO DISPOSITIVO",
  "idtecnico": "0", "tecnico": "SIN ASIGNAR", "grupo": "",
  "fueraCiudad": "N", "fueraTaller": "N",
  "consideracion": "", "comentario": "", "motivo": "",
  "concesionario": "9980000000006 SIN CONCESIONARIOS", "familia": "HU"
}
```

**Comportamiento verificado (27/10/2026, supervisor 1617):**

| Caso | Resultado |
|---|---|
| Con `ordenServicio` = OS1025141913 | Devuelve la OS **sin importar las fechas ni el taller** (probado con 01/01/2025–02/01/2025 y taller 0, 13) |
| Sin OS (`"0"`), 01/10–27/10/2026, taller **10** | Devuelve la OS (fecha de la OS: 19/10/2026) |
| Sin OS, mismas fechas, taller **13** (el del login) | Vacío: la OS es del taller 10 |
| Sin OS, mismas fechas, taller **0** (TODOS LOS TALLERES) | **Vacío** ⚠️ (pregunta 4) |
| `ordenServicio` = `""` | Igual que `"0"` |
| `ordenServicio` = `"OS"` (sin número) | **Error del servidor** — no enviarlo nunca |
| `opcion` = 23 con la OS | Vacío (la OS no está recepcionada) |

### `POST /GuardartecnicoAsignadoSysHunter` — guardar (v2, provisional)

Cuerpo `GuardarTecnicoDTO` (todos string), armado en `AsignacionMapper.guardar`. Fragmento Android
(29/10/2026): `GuardarTecnicoSyshunter(opcion, datoTecnico, turnoID, guardaTecnico, ordenNetsuite,
trabajoNetsuite, vehiculoNetsuite, clienteId, grupo, tallerId, tallerFuera, tallerCiudad,
ordenServicioId, ordenTrabajoId, vehiculoId, clienteNetsuite)`, con los valores de la fila elegida.

| Campo | Propuesta | Origen |
|---|---|---|
| `opcion` | **`"8"`** (confirmado por el usuario, 30/10/2026; antes `"1"` provisional → HTTP 500). En `AsignacionMapper.opcionGuardar` | Pregunta 1 |
| `usuario` | `usuarioId` | Sesión |
| `orderServicio` | **`idOrdenServicio`** (id interno, `3454477`). Probado 05/11/2026: con el número de OS (`1025141883`) el servidor responde **500** (6 de 6); con el id guarda | ConsultaSupervisor |
| `orderTrabajo` | **`idOrdenTrabajo`** (`172421`). Probado 05/11/2026: con el nombre de la O/T (`OT0000172580`) el servidor responde **500** (2 de 2) | ConsultaSupervisor |
| `vehiculo` | `idVehiculo` | ConsultaSupervisor |
| `cliente` | `idCliente` | ConsultaSupervisor |
| `grupo` | **`familia`** de ConsultaSupervisor (`HU`). Android: `grupo // familia producto` (05/11/2026); el campo `grupo` de la fila viene vacío | ConsultaSupervisor |
| `taller` | `idTaller` | ConsultaSupervisor |
| `atencionturno` | `idTurno` (Android: `turnoID`) | ConsultaSupervisor |
| `tecnico` | Código del técnico (combo opción 4; Android `guardaTecnico // id tecnico`); SIN ASIGNAR = `"0"` | Pantalla |
| `tallerFuera` | `S` / `N` (como los devuelve ConsultaSupervisor); `N` si SIN ASIGNAR | *Fuera Taller* |
| `tallerCiudad` | `S` / `N`; `N` si SIN ASIGNAR | *Fuera Ciudad* |
| `ordenServicioNetsuite`, `ordenTrabajoNetsuite`, `VehiculoNetsuite`, `clienteNetsuite` | **Provisional:** los mismos `idOrdenServicio`, `idOrdenTrabajo`, `idVehiculo`, `idCliente`. ConsultaSupervisor no trae campos Netsuite y `ConsultaOrdenes` responde con `idOrdenServicio` (29/10/2026) | Pregunta 2 |
| `subsidiaria` | `subsidiaria.codigo` | Sesión |

El DTO **no tiene campo para el Comentario Técnico** (pregunta 3).

> No se ha llamado a este método en Desa: **escribe** en el sistema. Se prueba solo con una OS de
> prueba acordada. Respuesta: el Swagger la declara `string` sin formato; si trae `codigo` distinto de
> `"1"` se trata como fallo, si no se muestra su texto. Lo enviado se ve en la consola (debug) como
> `[API]   enviado: {...}`.
>
> `guardaTecnico` (Android) no tiene campo en el DTO: por confirmar (pregunta 1).
>
> Antes de enviar se abre la ventana **"JSON a enviar"** (como en Recepción, widget común
> `lib/widgets/json_preview_dialog.dart`) con el cuerpo de cada POST; solo *Enviar* lo manda (pedido
> del usuario, 30/10/2026).

## Mapa de rutas: dónde se llama cada una (27/10/2026)

Cadena: **pantalla** (`lib/screens/asignacion/asignacion_screen.dart`) → **estado**
(`lib/state/asignacion_state.dart`) → **repositorio** (`lib/repositories/api_taller_repository.dart`)
→ API. Los parámetros y el mapeo están en `lib/repositories/asignacion_mapper.dart`.

| Ruta | Estado | Pantalla (quién la dispara) | Estado / repositorio |
|---|---|---|---|
| `GET /ConsultatecnicoAsignar?opcion=6` (talleres) | ✅ | Al abrir: `initState` → `_iniciar()`; botón *Reintentar* si falló la carga. Se muestra en el filtro **Taller** | `cargarCatalogos()` → `fetchTalleresAsignacion()` → `_comboAsignar('6')` |
| `GET /ConsultatecnicoAsignar?opcion=4` (técnicos a asignar) | ✅ | Al abrir, junto con los talleres (`Future.wait`). Se usa en el selector de técnico de cada O/T y en el diálogo de *Todas* / *Asignar seleccionadas* (con SIN ASIGNAR) | `cargarCatalogos()` → `fetchTecnicosAsignar()` → `_comboAsignar('4')` |
| `GET /ConsultaSupervisor` (lista, `opcion` 7 / 23) | ✅ | `_buscar()`: al abrir (tras los combos), botón Buscar, Limpiar, cambio de *Fecha Inicio*, Enter en *Orden Servicio* | `buscar()` → `fetchAsignacion()` → `AsignacionMapper.parametros` / `lista` |
| `POST /GuardartecnicoAsignadoSysHunter` | ✅ provisional | Botones *Grabar* (una O/T), *Todas*, *Asignar seleccionadas*: una llamada **por O/Trabajo**; la pantalla solo cambia en las que el servidor aceptó y avisa cuáles fallaron. Los checks *Fuera Taller/Ciudad* de cada tarjeta se envían al grabar esa O/T | `_guardar()` → `AsignacionState.guardar()` → `guardarAsignacion()` → `AsignacionMapper.guardar` |
| `GET /ConsultatecnicoAsignar?opcion=2` (técnicos para filtrar) | ➡️ spec 007 | No es de esta pantalla: es el filtro *Técnico* de **Chequeo › Chequeos** | — |
| `GET /ConsultatecnicoAsignar?opcion=24` (convenios) | ❌ | Sin uso definido (pregunta 5) | — |
| `GET /ConsultaData`, `GET /ConsultasGeneralesNetsuite` | ➡️ spec 007 | No son de esta pantalla: **Chequeo › Chequeos** y **Chequeo › Novedad** | — |

## Historias de usuario

### HU-1 — Combos reales (P1)

1. Al abrir la pantalla se cargan, una vez por sesión, el combo **Taller** (`opcion=6`) y el combo
   **Técnico** de cada O/Trabajo (`opcion=4`), con el `usuarioId` del supervisor.
2. El filtro Taller inicia con el **taller del login** (`LoginTaller.taller`) si está en la lista; si
   no, con el primero (pregunta 4).
3. "SIN ASIGNAR" (código 0) va **primero** en el combo de técnico aunque el API lo envíe al final.
4. Sin `API_BASE_URL` (demo) se usan los catálogos de ejemplo de hoy.

### HU-2 — Lista desde ConsultaSupervisor (P1)

1. *Buscar* llama a `ConsultaSupervisor` con los filtros (tabla de parámetros). Si el campo
   O/Servicio tiene un número, se envía `OS` + número y **se ignoran fechas y taller** (así responde
   el servidor); si está vacío, `"0"`.
2. *O/S Recepcionada* marcado → `opcion=23`; desmarcado → `opcion=7`.
3. Las filas se agrupan por `ordenservicio`; cada tarjeta muestra: O/Servicio, cliente,
   identificación, O/T, `vehiculo` (texto tal cual), producto, tipo de trabajo, concesionario,
   comentario, técnico actual (`idtecnico`/`tecnico`) y *Fuera Taller* / *Fuera Ciudad* (`S`/`N`).
4. Se conservan en el modelo los ids que necesita el guardado (`idOrdenServicio`,
   `idOrdenTrabajo`, `idVehiculo`, `idCliente`, `grupo`, `idTaller`, `idTurno`).
5. Lista vacía: "No hay O/Trabajo para el criterio de búsqueda." Error del API: mensaje y botón
   *Reintentar*.

### HU-3 — Asignar y guardar (P1, bloqueada)

1. Las reglas actuales se mantienen: SIN ASIGNAR limpia *Fuera Taller* / *Fuera Ciudad*; asignar a
   *Todas* o a las seleccionadas con un diálogo.
2. *Guardar* envía un `GuardartecnicoAsignadoSysHunter` **por O/Trabajo modificada** y muestra el
   resultado por O/Trabajo.
3. Detalle bloqueado hasta resolver las preguntas 1–3.

## Requisitos funcionales

| Id | Requisito |
|---|---|
| FR-001 | Combos de Taller (`opcion=6`) y Técnico (`opcion=4`) desde `ConsultatecnicoAsignar` con el `usuarioId` de la sesión. |
| FR-002 | Lista desde `ConsultaSupervisor`; fechas `dd/MM/yyyy`; OS = `"OS"+número` o `"0"`; `opcion` 7/23. |
| FR-003 | Nunca enviar `ordenServicio = "OS"` sin número. |
| FR-004 | Agrupar por `ordenservicio` y conservar los ids para el guardado. |
| FR-005 | `S`/`N` del API ↔ checks *Fuera Taller* / *Fuera Ciudad*. |
| FR-006 | `usuario` y `subsidiaria` salen de la sesión global (spec 002, FR-009). |
| FR-007 | Modo demo (sin `API_BASE_URL`) sigue funcionando con datos de ejemplo. |

## Preguntas abiertas

1. ✅ Resuelta (30/10/2026): `opcion = "8"` (confirmado por el usuario). Sigue abierto: ¿qué es
   **`guardaTecnico`** del fragmento Android? El DTO no tiene ese campo.
2. [PROVISIONAL] Campos `…Netsuite` = los mismos ids de `ConsultaSupervisor` (ver contrato).
   Confirmar con backend, y qué responde el servicio. `atencionturno` = `idTurno` ✅ (fragmento Android).
3. [NEEDS CLARIFICATION] El DTO no tiene **Comentario Técnico**: ¿se envía en otro campo, en otro
   método, o se quita de la pantalla?
4. [NEEDS CLARIFICATION] Con **taller = 0 (TODOS LOS TALLERES)** y sin OS, `ConsultaSupervisor`
   devuelve vacío. ¿Es un error del backend o el supervisor siempre debe elegir un taller? ¿El taller
   por defecto es el del login (13 en la prueba)?
5. [NEEDS CLARIFICATION] Combo **Convenio** (`opcion=24`) y `convenio` del login: ¿dónde se usa en
   esta pantalla?
6. [NEEDS CLARIFICATION] ¿Qué rango de fechas por defecto? (hoy la pantalla usa "hoy").
7. ⚠️ **Desa ≠ producción:** en producción (`:9443/ApiTaller`) estos métodos **no** reciben
   `subsidiaria`. Confirmar con backend antes de salir a producción.

## Notas para próximas specs (verificado en Desa el 27/10/2026)

- `GET /ConsultaData?fechaini&fechafin&tecnico&ordenServicio&usuario&subsidiaria`: O/S asignadas a
  un técnico (Chequeos). Con una OS SIN ASIGNAR responde `{"results":[]}`.
- `GET /ConsultasGeneralesNetsuite?opcionWs=6&subsidiaria=2`: catálogo de Novedades,
  `{"results":[{codigo, descripcion}]}` (19 ítems; hay descripciones repetidas con códigos distintos,
  p. ej. "Ninguna" 0 y 1). En **producción** sus parámetros son otros (`ordenservicio`, `vehiculo`,
  `usuario`, `opcion`).

## Criterios de éxito

- SC-001: `flutter test --exclude-tags live` pasa con las pruebas nuevas (mapper de
  `ConsultaSupervisor`, armado de parámetros, combos).
- SC-002: En Chrome con `config/desa.json`, supervisor 1617: OS1025141913 aparece con su O/T
  OT0000172551 SIN ASIGNAR; filtrando 01/10–27/10/2026 y taller GUAYAQUIL VERNAZA también aparece.
- SC-003: Los combos muestran los 18 técnicos del supervisor y los 7 talleres.
- SC-004 (cuando se desbloquee A3): asignar un técnico a una OS de prueba y verlo en
  `ConsultaSupervisor` y en `ConsultaData` del técnico.

### Cuerpo confirmado por el usuario (05/11/2026)

`orderServicio` = `idOrdenServicio` (3465123) · `orderTrabajo` = `idOrdenTrabajo` (172580) ·
`ordenServicioNetsuite` = **OS con prefijo** (`OS1025141923`) · `ordenTrabajoNetsuite` = **nombre de la
O/T** (`OT0000172580`) · `VehiculoNetsuite`/`clienteNetsuite` = mismos ids que `vehiculo`/`cliente`.
