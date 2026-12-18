# Casos de prueba en Chrome — Recepción, Asignación y Chequeo (Desa)

Datos verificados en **ApiTaller Desa** el 27/10/2026. Se buscó día por día del **01/01/2026 al
27/10/2026**, en los 6 talleres. Solo se usaron consultas; no se escribió nada. Hay **18 OS**:
**1 sin recepción** y **6 con técnico** (asignado por O/T).

## Antes de empezar

1. Abre **http://127.0.0.1:8080** en Chrome. La app debe estar levantada con `config/desa.json`.
2. Entra con tu **usuario supervisor** (usuarioId 1617, `UsuarioNet` 2650) y la subsidiaria
   **Ecuador**.
3. Pulsa **F12**, abre la pestaña **Red / Network** y escribe `Consulta` en el filtro.
4. En cada búsqueda revisa dos cosas:
   - **Pantalla:** el resultado esperado de la tabla.
   - **Red:** haz clic en la llamada. En **Carga útil / Payload** están los parámetros y en
     **Respuesta / Response** lo que devolvió el servidor.

> El filtro **Fecha Inicio** también fija la **Fecha Final** al mismo día. Para buscar por OS,
> escribe solo los números (`1025141913`) y pulsa Enter.

## 1. Recepción — `ConsultaRecepcion`

| # | Pasos | En pantalla | En Red |
|---|---|---|---|
| R1 | Buscar OS `1025141913` | **Aparece**: está pendiente de recepción | `ConsultaRecepcion?…orden=1025141913` → 1 fila |
| R2 | Buscar OS `1025141883` | **No aparece**: ya tiene recepción | 0 filas |
| R3 | Buscar OS `1099999999` | No aparece: no existe | 0 filas |

⚠️ **No guardes la recepción de la OS1025141913.** Es la única OS sin recepción en Desa.

## 2. Asignación — `ConsultaSupervisor` + combos (opción 4 y 6)

| # | Pasos | En pantalla | En Red |
|---|---|---|---|
| A0 | Abrir la pantalla | Combo Taller (7 talleres) con el taller del login | `ConsultatecnicoAsignar?opcion=6` y `opcion=4` |
| A1 | OS `1025141913` | 1 tarjeta: OT0000172551 **SIN ASIGNAR** | `ConsultaSupervisor` con `ordenServicio=OS1025141913`, `opcion=7` |
| A2 | OS `1025141883` | 2 O/T: OT0000172421 = **FRANKLIN JARAMILLO**, OT0000172422 = SIN ASIGNAR | igual |
| A3 | OS `1025141803` | 1 tarjeta con **4 O/T** → probar el botón **Todas** (solo cambia la pantalla) | igual |
| A4 | Fecha **19/10/2026** + taller **GUAYAQUIL VERNAZA** | OS1025141913 | `ordenServicio=0`, `taller=10` |
| A5 | Fecha **04/06/2026** + taller **GUAYAQUIL EXPRESS** | 2 OS, 5 O/T: 1782 (ORTIZ), 1783 (OT0000172323 = RIOS; las otras 3 SIN ASIGNAR) | `taller=1` |
| A6 | Fecha **02/10/2026** + taller **QUITO** | OS1025141908 y OS1025141909 | `taller=2` |
| A7 | Fecha **28/07/2026** + taller **13** | OS1025141827 | `taller=13` |
| A8 | Igual que A4 + marcar **O/S Recepcionada** | **Desaparece** la OS1025141913: no tiene recepción | `opcion=23` → 0 filas |
| A9 | Fecha **03/09/2026** + VERNAZA + **O/S Recepcionada** | **Siguen** OS1025141883 (2 O/T) y OS1025141884 | `opcion=23` → 3 filas |
| A10 | Taller **TODOS LOS TALLERES**, sin OS | "No hay O/Trabajo…" (pregunta 4 de la spec 006) | `taller=0` → vacío |
| A11 | Fecha **27/10/2026**, cualquier taller | "No hay O/Trabajo…" | vacío |

*Grabar*, *Todas* y *Asignar seleccionadas* **no** generan llamadas `Guardar…` en Red.

## 3. Chequeo › Chequeos — `ConsultaData` + combo Técnico (opción 2)

| # | Pasos | En pantalla | En Red |
|---|---|---|---|
| C0 | Abrir la pestaña | Combo Técnico con **TODOS LOS TECNICOS** primero; empieza en **NAVARRETE** (tú) | `ConsultatecnicoAsignar?opcion=2`; `ConsultaData` con `tecnico=2650` |
| C1 | Técnico **FRANKLIN JARAMILLO** + fecha **03/09/2026** | OS1025141883 con **1 O/T** (OT0000172421) | `tecnico=2620`, `ordenServicio=0` |
| C2 | FRANKLIN + OS `1025141883` | La OS con **2 O/T**. La OT0000172422 no es de FRANKLIN: con OS, el servidor trae todas las O/T | `ordenServicio=1025141883` |
| C3 | Técnico **LUIS GORDILLO** + fecha **18/08/2026** | OS1025141864 (OT0000172371) | `tecnico=2623` |
| C4 | Técnico **RONY ALVARADO** + fecha **22/05/2026** | OS1025141734 (OT0000172236) | `tecnico=2423` |
| C5 | Tú (NAVARRETE) + cualquier fecha | "No hay O/Servicio…": no tienes O/T asignadas | `tecnico=2650` |
| C6 | **TODOS LOS TECNICOS** + fecha **03/09/2026** | Vacío (pregunta 8 de la spec 007) | `tecnico=0` → vacío |
| C7 | Tocar una O/T del API (p. ej. C3) | *Mensaje de confirmación* (original) → **Aceptar** abre **Recepción de Taller** → marcar Con/Sin Novedad → **Grabar** abre el formulario de **Chequeo** con el cliente y el vehículo de la O/T. Flujo original: no guarda en el API | sin llamadas |

**No se pueden probar desde tu usuario.** MAXIMO ORTIZ (2387, OS1025141782 del 04/06) y ALEX
RIOS (2537, OS1025141783 del 04/06) tienen OS asignadas y `ConsultaData` las devuelve, pero
**no están en tu combo de técnicos**.

## 4. Chequeo › Novedad — `ConsultaSupervisor` (opción 7) + catálogo

| # | Pasos | En pantalla | En Red |
|---|---|---|---|
| N0 | Abrir la pestaña | Taller del login; combo Novedad con 19 ítems ("Ninguna" aparece 2 veces) | `ConsultatecnicoAsignar?opcion=6` y `ConsultasGeneralesNetsuite?opcionWs=6` |
| N1 | Fecha **19/10/2026** + GUAYAQUIL VERNAZA | 1 tarjeta (OS1025141913 · OT0000172551) | `ConsultaSupervisor` con `opcion=7`, `taller=10` |
| N2 | Fecha **03/09/2026** + GUAYAQUIL VERNAZA | 3 tarjetas: 1883 ×2 y 1884 | igual |
| N3 | Fecha **23/06/2026** + GUAYAQUIL VERNAZA | 4 tarjetas de la OS1025141803 | igual |
| N4 | Elegir una novedad y pulsar **Grabar** | Aviso "no se envió nada" | sin llamadas |

## Lo que Desa no permite probar hoy

| Caso | Por qué |
|---|---|
| Más de 1 OS sin recepción | Solo existe la OS1025141913. Hay que crear OS nuevas en Desa |
| OS sin recepción **con** técnico | No existe ninguna |
| **Fuera Taller / Fuera Ciudad = S** | Las 18 OS tienen `N` |
| Usuario **técnico** (rol T): combo bloqueado y solo sus O/T | Hace falta un usuario técnico de Desa, p. ej. FRANKLIN (2620) |
| Talleres MANTA (4) y SANTO DOMINGO (8) | Sin OS en 2026 |

## Todas las OS encontradas

| OS | Fecha | Taller | O/T | ¿Recepción? | Técnico (por O/T) |
|---|---|---|---|---|---|
| **OS1025141913** | 19/10/2026 | 10 VERNAZA | OT0000172551 | **NO** | — |
| OS1025141908 | 02/10/2026 | 2 QUITO | OT0000172522 | Sí | — |
| OS1025141909 | 02/10/2026 | 2 QUITO | OT0000172523 | Sí | — |
| OS1025141897 | 28/09/2026 | 10 VERNAZA | OT0000172487 | Sí | — |
| OS1025141883 | 03/09/2026 | 10 VERNAZA | OT0000172421, …422 | Sí | 172421 → 2620 FRANKLIN |
| OS1025141884 | 03/09/2026 | 10 VERNAZA | OT0000172424 | Sí | — |
| OS1025141864 | 18/08/2026 | 10 VERNAZA | OT0000172371 | Sí | 2623 GORDILLO |
| OS1025141827 | 28/07/2026 | 13 | OT0000172350 | Sí | — |
| OS1025141803 | 23/06/2026 | 10 VERNAZA | OT0000172340 a …343 (4) | Sí | — |
| OS1025141798 | 22/06/2026 | 1 EXPRESS | OT0000172335 | Sí | — |
| OS1025141795 | 17/06/2026 | 1 EXPRESS | OT0000172331 a …334 (4) | Sí | — |
| OS1025141791 | 15/06/2026 | 1 EXPRESS | OT0000172329 | Sí | — |
| OS1025141792 | 15/06/2026 | 1 EXPRESS | OT0000172330 | Sí | — |
| OS1025141782 | 04/06/2026 | 1 EXPRESS | OT0000172322 | Sí | 2387 ORTIZ |
| OS1025141783 | 04/06/2026 | 1 EXPRESS | OT0000172323 a …326 (4) | Sí | 172323 → 2537 RIOS |
| OS1025141734 | 22/05/2026 | 1 EXPRESS | OT0000172236 | Sí | 2423 ALVARADO |
| OS1025141733 | 21/05/2026 | 10 VERNAZA | OT0000172231 | Sí | — |
| OS1025141620 | 27/02/2026 | 13 | OT0000170396, …397 | Sí | — |

*¿Recepción?*: la OS aparece en `ConsultaSupervisor` opción 23 y `ConsultaRecepcion` ya no la
devuelve. Las dos fuentes coincidieron en las 18 OS.
