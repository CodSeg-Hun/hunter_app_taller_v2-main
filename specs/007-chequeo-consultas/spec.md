# Especificación: Chequeo (Chequeos y Novedad) — consultas contra ApiTaller

| Campo | Valor |
|---|---|
| Id | 007-chequeo-consultas |
| Rama | `006-asignacion-tecnico` (con commit) |
| Estado | En curso — consultas implementadas, falta revisión en Chrome (T010); guardado fuera de alcance (otra spec) |
| Depende de | [001](../001-login-https/spec.md) (rol), [002](../002-recepcion-api/spec.md) (sesión, `ApiTaller`), [006](../006-asignacion-tecnico/spec.md) (`ConsultaSupervisor`, combo Taller) |
| Versión | 1 (27/10/2026) |

## Contexto

La sección **Chequeo** (`lib/screens/chequeo/chequeo_screen.dart`) tiene dos pestañas, **Chequeos** y
**Novedad**. Antes de esta spec ambas salían de datos de ejemplo (`fetchWorkOrders`).

Código Android compartido por el usuario (27/10/2026):

| Pestaña | Llamadas Android |
|---|---|
| Chequeos (técnico: "cargue todas las OS que fueron asignadas a él y puedan ser chequeadas") | `ConsultarDatos(fecini, fecfin, orden, tecnico, usuario)` → **`ConsultaData`**; `orden` vacío = `"0"` (**sin** prefijo `OS`); `tecnico` = `datoTecnico` del combo |
| Novedad | `ConsultarSupervisor(fecini, fecfin, "OS"+orden \| "0", opcion "7", taller, usuario)` → **`ConsultaSupervisor`**; `ConsultageneralNetsuite("6")` → **`ConsultasGeneralesNetsuite`** (catálogo de incidencias) |
| Combos | `ConsultarTecnicoAsignar("2", usuario)` = listado de técnicos (filtro) |

Regla pedida por el usuario (27/10/2026): **el técnico solo ve sus O/T; el supervisor ve las suyas por
defecto y puede elegir otro técnico o TODOS.**

## Alcance

| # | Elemento | Estado |
|---|---|---|
| A1 | Chequeos: filtro Técnico por rol (`ConsultatecnicoAsignar` opción 2) | Hecho (falta revisión) |
| A2 | Chequeos: lista desde `ConsultaData` | Hecho (falta revisión); fila verificada con OS1025141883 |
| A3 | Novedad: lista desde `ConsultaSupervisor` (opción 7) + combo Taller (opción 6) | Hecho (falta revisión) |
| A4 | Novedad: catálogo desde `ConsultasGeneralesNetsuite` (`opcionWs=6`) | Hecho (falta revisión) |

**Fuera de alcance (otra spec, en espera):** guardar la novedad y guardar el chequeo (las pantallas
originales `ChequeoRecepcionScreen` / `ChequeoFormScreen` abren con la O/T del API, pero no envían
nada). En la pantalla: *Grabar* de Novedad avisa "no se envió nada"; tocar una
O/T del API abre las pantallas originales del chequeo, que **no guardan en el API** (sus mensajes
son los del demo original).

## Contrato

Swagger Desa (27/10/2026): `GET` con query de strings y Bearer. Detalle en
[`contracts/chequeo-consultas.openapi.yaml`](contracts/chequeo-consultas.openapi.yaml).

| Ruta | Parámetros (Desa) | Respuesta verificada |
|---|---|---|
| `GET /ConsultaData` | `fechaini`, `fechafin` (dd/MM/yyyy), `tecnico` (código), `ordenServicio` (dígitos, `OS`+dígitos o `0`), `usuario`, `subsidiaria` | Verificado con **OS1025141883** (03/09/2026, técnico 2620): misma forma que `ConsultaSupervisor` + `estadoOS`, `recepcionado` (bool), `estado`; sin `fueraTaller`/`fueraCiudad`/`grupo`. **`tecnico=0` devuelve vacío** (pregunta 8) |
| `GET /ConsultatecnicoAsignar?opcion=2` | `opcion`, `usuario`, `subsidiaria` | `{"respuesta":[{codigo, descripcion}]}`: 18 técnicos + `TODOS LOS TECNICOS` (0) al final |
| `GET /ConsultaSupervisor` (opción 7) | igual que la spec 006 | igual que la spec 006 |
| `GET /ConsultasGeneralesNetsuite` | `opcionWs=6`, `subsidiaria` | `{"results":[{codigo, descripcion}]}`: 19 ítems; descripciones repetidas ("Ninguna" 0 y 1; "No hay con quien hablar" 9 y 10) |

> ⚠️ En **producción** (`:9443/ApiTaller`) `ConsultaData` no recibe `subsidiaria` y
> `ConsultasGeneralesNetsuite` recibe `ordenservicio`, `vehiculo`, `usuario`, `opcion` (pregunta 7).

## Mapa de rutas: dónde se llama cada una

Cadena: **pantalla** (`lib/screens/chequeo/chequeo_screen.dart`) → **repositorio**
(`lib/repositories/api_taller_repository.dart`) → API. Parámetros y mapeo en
`lib/repositories/chequeo_mapper.dart`. No hay clase de estado: cada pestaña guarda el suyo con
`setState`, como antes.

| Pestaña | Ruta | Quién la dispara | Repositorio |
|---|---|---|---|
| Chequeos | `ConsultatecnicoAsignar?opcion=2` | Al abrir (`_ChequeoTab._iniciar`), **solo si es supervisor** (S/V). El técnico no lo llama: su combo es él mismo | `fetchTecnicosChequeo()` |
| Chequeos | `ConsultaData` | `_ChequeoTab._buscar()`: al abrir, Buscar, Limpiar, cambio de *Fecha Inicio*, Enter en *Orden Servicio* | `fetchChequeos(tecnico:…)` |
| Novedad | `ConsultatecnicoAsignar?opcion=6` | Al abrir (`_NovedadTab._iniciar`), en paralelo con el catálogo | `fetchTalleresAsignacion()` (spec 006) |
| Novedad | `ConsultasGeneralesNetsuite?opcionWs=6` | Al abrir (`_NovedadTab._iniciar`) | `fetchNovedadesChequeo()` |
| Novedad | `ConsultaSupervisor` (opción 7) | `_NovedadTab._buscar()`: al abrir, Buscar, Limpiar, cambio de *Fecha*, Enter en *Orden Servicio* | `fetchAsignacion()` (spec 006) |
| — | Guardar novedad / chequeo | ❌ otra spec | — |

## Historias de usuario

### HU-1 — Filtro Técnico según el rol (P1)

1. **Técnico** (rol `T`): el combo muestra solo a él (`UsuarioNet` del login, pregunta 1) y está
   **bloqueado**; no se llama a la opción 2.
2. **Supervisor** (rol `S` o `V`): combo de `ConsultatecnicoAsignar` opción 2 con
   `TODOS LOS TECNICOS` **primero**. Por defecto él mismo si está en la lista; si no, TODOS.
3. Sin sesión (modo demo sin login real) se comporta como supervisor.
4. Un técnico sin `UsuarioNet` no consulta: "Tu usuario no tiene código de técnico. Avisa a
   Sistemas." (vacío **no** es "todos").

### HU-2 — Chequeos desde ConsultaData (P1)

1. *Buscar* llama a `ConsultaData` con fechas, técnico del combo, OS (solo dígitos, como Android) y
   `usuario`/`subsidiaria` de la sesión.
2. Agrupa por O/Servicio; cabecera con identificación, cliente y vehículo de la fila.
3. Vacío: "No hay O/Servicio para el criterio." Error: mensaje y *Reintentar*.
4. Tocar una O/T sigue el **flujo original** (`aa6d17f init`): *Mensaje de confirmación* (Cancelar /
   Aceptar) → **Recepción de Taller** → Con/Sin Novedad → formulario de **Chequeo**. Con una O/T del
   API esas pantallas muestran el cliente y el vehículo de la fila (`ChequeoMapper.ordenDesdeOt`).
   Regla del usuario (27/10/2026): **no se crean ventanas nuevas**; lo no implementado conserva la
   ventana o diálogo original y, si acaso, solo cambia el texto del mensaje.

### HU-3 — Novedad (P1)

1. Al abrir carga Taller (opción 6) y el catálogo de Novedades; taller por defecto = el del login.
2. *Buscar* llama a `ConsultaSupervisor` (opción 7) con la fecha del día (desde = hasta), taller y OS.
3. El combo *Novedad* de cada tarjeta usa el **código** del catálogo (hay descripciones repetidas).
4. *Grabar* no envía nada: avisa que el guardado va en otra spec.

## Requisitos funcionales

| Id | Requisito |
|---|---|
| FR-001 | Técnico (T) solo consulta sus O/T; supervisor (S/V) elige técnico o TODOS (`0`). |
| FR-002 | `ConsultaData`: fechas `dd/MM/yyyy`; OS solo dígitos o `"0"`; `tecnico` nunca vacío. |
| FR-003 | Combos con la opción "todos" (código 0) primero. |
| FR-004 | Catálogo de Novedades identificado por código. |
| FR-005 | `usuario` y `subsidiaria` salen de la sesión global. |
| FR-006 | Modo demo sigue funcionando con datos de ejemplo. |
| FR-007 | No se llama a ningún método que escriba. |

## Preguntas abiertas

1. [NEEDS CLARIFICATION] ¿El código del técnico (`tecnico` de `ConsultaData`, combo opción 2) es
   **`UsuarioNet`** del login? Indicio: el supervisor de prueba tiene `UsuarioNet` 2650 y en el combo
   aparece "NAVARRETE ANCHUNDIA PABLO ANDR" con código 2650.
2. ✅ Resuelta (27/10/2026): `ConsultaData.ordenServicio` acepta **solo dígitos** (como Android) y
   también `"OS"+número`; la app envía dígitos.
3. ✅ Resuelta (27/10/2026, OS1025141883): la fila de `ConsultaData` tiene la forma de
   `ConsultaSupervisor` (más `estadoOS`, `recepcionado`, `estado`). Ojo: `recepcionado` vino `false`
   aunque la OS sale en `ConsultaSupervisor` opción 23 (recepcionadas). El técnico se asigna **por
   O/T**: con OS informada el servidor ignora `tecnico` y devuelve todas las O/T de la OS (la
   OT0000172422 viene sin técnico); sin OS, solo las del técnico.
4. [NEEDS CLARIFICATION] Novedad: Android tiene **fecha inicio y fin**; la pantalla tiene una sola
   fecha. ¿Se cambia a rango?
5. [NEEDS CLARIFICATION] Novedad: ¿el técnico ve todas las O/T del taller (como hace Android con
   `ConsultaSupervisor`) o solo las suyas?
6. [NEEDS CLARIFICATION] Catálogo con descripciones repetidas: ¿se muestran ambas o se depura en el
   backend?
7. ⚠️ **Desa ≠ producción** en los parámetros de `ConsultaData` y `ConsultasGeneralesNetsuite`.
8. [NEEDS CLARIFICATION] `ConsultaData` con **`tecnico=0` (TODOS LOS TECNICOS) devuelve vacío**
   (03/09/2026 y septiembre completo), aunque el combo opción 2 ofrece esa opción. ¿Error del
   backend, o el supervisor debe elegir siempre un técnico? Igual que el taller 0 de la spec 006.

## Criterios de éxito

Casos de prueba con datos reales de Desa: `casos-prueba.md` (en git, commit `ca3357f`) (lista para marcar:
`datos-prueba.txt`).


- SC-001: `flutter test --exclude-tags live` pasa con las pruebas nuevas (`test/chequeo_test.dart`).
- SC-002: En Chrome, supervisor: el combo Técnico muestra TODOS + 18 técnicos, inicia en él mismo y
  en Red sale `ConsultaData` con `tecnico=<su código>`; al elegir TODOS, `tecnico=0`.
- SC-003: Con un usuario técnico (rol T) el combo está bloqueado en su nombre y no aparece
  `ConsultatecnicoAsignar?opcion=2` en Red.
- SC-004: Novedad: taller del login, 19 novedades en el combo y en Red `ConsultaSupervisor` con
  `opcion=7`; *Grabar* no genera llamadas.
- SC-005: supervisor, técnico **FRANKLIN JARAMILLO (2620)**, fecha 03/09/2026 (o OS 1025141883):
  aparece la OS1025141883 con OT0000172421 / OT0000172422, cliente JORGE FRANCISCO MENA NARANJO.
