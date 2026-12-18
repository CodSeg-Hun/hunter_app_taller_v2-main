# Especificación: Fotos de la recepción y envío en línea

| Campo | Valor |
|---|---|
| Id | 005-fotos-recepcion |
| Rama | `logs-dispositivo` (no se integra a `main` hasta aprobar) |
| Estado | En validación — v4 implementada (138/138); falta probar en el A24 |
| Depende de | [004](../004-guardar-recepcion/spec.md) (guardado de la recepción) |
| Versión | **4 (21/10/2026): envío EN LÍNEA con animación de progreso; sin segundo plano ni reintentos.** v3/v2: cola en segundo plano (retirada). v1: bloqueante sin animación. |

## Contexto

La spec 004 guarda la recepción con `POST /GuardaRecepcionNuevo`. Las fotos van por
**`POST /ImagentoServerRecepcion`, un POST por foto**, con la imagen en base64.

Decisiones del usuario (21/10/2026), versión vigente (v4):

1. El envío es **en línea**: el usuario espera en pantalla con una **animación de progreso**. No hay
   cola en segundo plano ni reintentos automáticos (se retiró lo de v2/v3).
2. Cada foto se envía **una vez**; si son 3, se esperan **las 3 respuestas** (éxito o error) y recién
   entonces la siguiente petición, `GuardaRecepcionNuevo`.
3. El backend necesita las fotos al guardar (PDF/correo): **fotos primero, luego la recepción**.

## Contrato

Swagger (21/10/2026): `POST /ImagentoServerRecepcion`, cuerpo JSON `GuardarTrabajoDTO` (todos string).
Se usan solo estos campos (el resto del DTO no se envía):

| Campo | Valor | Origen | Ejemplo |
|---|---|---|---|
| `orden` | `idOrdenServicio` | Orden | `3461846` |
| `usuario` | `usuarioId` | Sesión | `1161` |
| `archivobit` | Imagen en **base64** (sin prefijo `data:`; sin codificar para URL) | Foto | `iVBORw0KGgo…` |
| `origen` | `REC` (fijo: recepción) | — | `REC` |
| `secuencial` | Número de la foto: `1`, `2`, `3`… (orden de captura) | — | `1` |
| `subsidiaria` | `subsidiaria.codigo` | Sesión | `2` |

> **Confirmado con la prueba real (21/10/2026): el servidor acepta JSON** (como declara el Swagger); el
> base64 va sin codificar para URL.

**Respuesta real** (HTTP 200): un arreglo JSON serializado como texto —
`"[{\"cODIGO\":\"1\",\"mENSAJE\":\"Imagen guardada en el servidor\",\"rUTA\":\"\",\"sTRIMAGEN\":\"\"}]"`.
Éxito = `cODIGO` = `"1"`; cualquier otro código es error y se muestra `mENSAJE`.

### Tiempos medidos (21/10/2026, OS 3461846, red cableada de la PC)

| Imagen | base64 | HTTP | Tiempo |
|---|---|---|---|
| 100 KB | 134 KB | 200 | 21 ms (150 ms el primero, con conexión nueva) |
| 401 KB | 535 KB | 200 | 405 ms |
| 1000 KB | 1333 KB | 200 | 1836 ms |

Las fotos de la app se capturan con ancho máximo 1600 px y calidad 70 (≈ 200–500 KB). Con datos
móviles el tiempo crecerá: se mantiene un **timeout de 60 s por foto** y se valida en el A24.

## Historias de usuario

### HU-1 — Envío en línea con animación (P1) — v4

1. Al pulsar *Enviar* (vista previa del JSON) se abre la ventana **"Enviando recepción"**, que no se
   puede cerrar mientras trabaja. Muestra una barra de avance y los pasos: *Foto 1 de N*, …,
   *Guardando recepción*, cada uno con su estado (en espera, en curso, ✓, ✗).
2. Orden: cada foto **una vez**, esperando **todas** las respuestas; luego `GuardaRecepcionNuevo`.
3. Sin `API_BASE_URL` (demo) el flujo es el mismo contra el repositorio de ejemplo.

### HU-3 — Máximo 10 fotos y comentario por foto (P1) — 21/10/2026

1. La recepción admite **mínimo 3 y máximo 10 fotos**. Al llegar a 10 se oculta *Agregar*; si se
   eligen varias de la galería, solo se agregan las que caben.
2. El **comentario** de cada foto (campo *Novedades* del visor) viaja en el DTO de
   `GuardaRecepcionNuevo`: foto 1 → `novedadA`, foto 2 → `novedadB`, … foto 10 → `novedadJ`.

### HU-2 — Resultado (P1)

1. Todo OK: "Recepción registrada · 3/3 fotos" y la respuesta del servidor. *Aceptar* vuelve a la
   búsqueda limpia (spec 004, HU-3).
2. Recepción OK con fotos con error: se muestra la advertencia "2/3 fotos. No se pudo enviar la
   foto 2: <motivo>". *Aceptar* vuelve a la búsqueda limpia.
3. Falla el guardado: se muestra el error y el usuario **sigue en el formulario** con lo capturado.
   - Sin conexión (la petición no salió): "No se envió la recepción: sin conexión. Puedes volver a
     enviarla."
   - Timeout / 5xx (ambiguo): "La recepción puede haberse registrado. Revisa en el sistema antes de
     volver a enviarla."
4. **Sin reintentos automáticos.** Si el usuario vuelve a pulsar *Enviar*, las fotos ya confirmadas
   en esa pantalla **no** se reenvían (solo las que fallaron) y luego se envía la recepción.

### HU-6 — Tiempos y traza (P2)

1. Timeout por foto de **60 s**; timeout de `GuardaRecepcionNuevo` de **90 s**; el resto del API 15 s.
   *Prueba en el A24 (21/10/2026):* fotos de 296/225/218 KB subieron en 398/562/309 ms, pero el
   guardado dio timeout a los 15 s (con las fotos ya en el servidor genera PDF/correo); el reintento
   automático a los 15 s lo registró. Por eso el guardado pasa a 90 s.
2. **Traza de API** (`ApiClient` + `TrazaApi`, 21/10/2026): por cada llamada se registra
   `[API] → MÉTODO URL`, `[API]   enviado: {…}`, `[API] ← HTTP código · ms` (o TIMEOUT / SIN
   CONEXIÓN / CIRCUITO ABIERTO) y `[API]   respuesta: …`. Se ocultan `passAPI`, `password` y el
   `token`; `archivobit` se resume como `<base64 N caracteres>`; respuestas de más de 2000 caracteres
   se recortan. Nunca se registra el encabezado `Authorization`.
3. Con la traza habilitada (`// HABILITAR SOLO PARA VER TRAZA quitar cuando este en PRODU`) se
   registra `[ImagentoServerRecepcion] OS… foto i/N · <KB> KB · <ms> ms` y el resultado del guardado,
   nunca el base64 ni el token.

## Requisitos funcionales

| Id | Requisito |
|---|---|
| FR-001 | *Enviar* abre la ventana de envío en línea con barra de avance y pasos; no se puede cerrar mientras envía. |
| FR-002 | Cada foto una vez → esperar las N respuestas (éxito o error) → `GuardaRecepcionNuevo`. |
| FR-003 | Fotos con error: se guarda igual y se advierte en el resultado. |
| FR-004 | Sin reintentos automáticos ni segundo plano; un nuevo *Enviar* manual no repite fotos confirmadas. |
| FR-005 | Error del guardado: el usuario sigue en el formulario; mensaje distinto para "no salió" y "ambiguo". |
| FR-006 | Cuerpo de la foto: `orden`, `usuario`, `archivobit`, `origen=REC`, `secuencial`, `subsidiaria`. |

## Preguntas abiertas

1. ~~¿JSON o formulario?~~ **Resuelta: JSON** (prueba real).
2. ~~¿Antes o después de guardar?~~ **Resuelta: antes**; si una foto no llega a tiempo, se guarda sin ella.
3. [NEEDS CLARIFICATION] ¿El comentario (caption) de cada foto se envía en algún campo?
4. ~~¿Qué responde el servidor?~~ **Resuelta (éxito):** `[{cODIGO:"1", mENSAJE:…}]` como texto.
5. [NEEDS CLARIFICATION] ¿Reenviar el mismo `secuencial` reemplaza la foto o la duplica?
6. [NEEDS CLARIFICATION] ¿Tamaño máximo aceptado por el servidor?
7. **Confirmado (21/10/2026): el reintento duplicaba la recepción.** Mitigado en la app con la
   verificación de HU-7. [NEEDS CLARIFICATION] ¿Es fiable que `ConsultaRecepcion` deje de devolver la
   OS al recepcionarla? Se recomienda además que el backend rechace duplicados por orden.
9. [NEEDS CLARIFICATION] Fotos: no hay consulta conocida para saber si una foto ya está en el
   servidor; si una foto da timeout pero se guardó, el reintento podría duplicarla (ver pregunta 5).
11. [NEEDS CLARIFICATION] **Dos usuarios con la misma OS** (p. ej. con 2 min de diferencia): la app no
    puede evitarlo sola. Se propone al backend: `GuardaRecepcionNuevo` exclusivo por OS (operación
    atómica con respuesta clara "OS ya recepcionada por … el …", no un 500 vacío), fotos atadas a la
    recepción, reserva opcional de la OS al abrirla y `ConsultaRecepcion` consistente.
10. ⚠️ `GET /ImagentoServer` **escribe** (respondió "Imagen guardada en el servidor" a una consulta
    sin imagen, 21/10/2026, orden 3461846). No usarlo como consulta.
8. [NEEDS CLARIFICATION] ¿El backend puede regenerar el PDF/correo cuando llega una foto tardía?

## Criterios de éxito

- SC-001: `flutter test --exclude-tags live` pasa con las pruebas nuevas.
- SC-002: Prueba real (OS 3461846, 21/10/2026): JSON aceptado; tiempos 21 ms / 405 ms / 1836 ms
  para 100 KB / 400 KB / 1 MB desde la PC.
- SC-003: En el A24 con datos móviles: *Enviar* responde al instante, la recepción se registra con sus
  fotos y, sin señal, queda en la cola y se envía al recuperarla (también tras cerrar y abrir la app).
