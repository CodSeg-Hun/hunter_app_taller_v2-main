# Tareas: 002-recepcion-api

Leyenda: `[x]` hecho y verificado · `[ ]` pendiente · `[B]` bloqueado por pregunta abierta.

## Fase 1 — Especificación

- [x] T001 Spec, plan y contrato `recepcion.openapi.yaml` (parámetros del Swagger + respuesta real)

## Fase 2 — Pruebas primero

- [x] T002 Pruebas de `UserSession`: todos los campos de `LoginTaller` y `dato()`
- [x] T003 Pruebas de `TokenServicio`: caché, vencimiento por `exp`, token sin `exp`, concurrencia, `invalidar()`
- [x] T004 Pruebas de `ApiTaller`: Bearer, reintento único ante 401
- [x] T005 Pruebas del mapeo `results[i]` → `ServiceOrder` (fecha, tipo, campos faltantes)
- [x] T006 Pruebas de `ApiTallerRepository.searchOrders`: parámetros, sesión, vacío, errores
- [x] T007 Prueba en vivo: login + `ConsultaRecepcion` con la OS de `config/prueba.json` (se salta sin `orden`)

## Fase 3 — Implementación

- [x] T008 `UserSession` con todos los campos; `ApiAuthRepository` los guarda
- [x] T009 `TokenServicio` y `ApiTaller`; el login usa el token en caché
- [x] T010 `RecepcionMapper` + ids opcionales en `ServiceOrder`
- [x] T011 `ApiTallerRepository` y cableado en `Repositories` (con `cerrarSesion()`)
- [x] T012 Recepción: lista inicial vacía con API y mensajes de error

## Fase 4 — Validación

- [x] T013 `flutter test --exclude-tags live` en verde (57/57; 32 nuevas, incluidas 4 del circuit breaker compartido)
- [ ] T014 `flutter test test/live` contra Desa — paso 1 OK y token real con `exp` de 1 h; falta `config/prueba.json` con `orden`
- [ ] T015 Prueba manual en el Samsung con una OS real
- [B] T016 Resolver preguntas abiertas 1–4 con backend/negocio (la 5 quedó resuelta)

## Fase 5 — Ajustes de filtros (v2, 21/10/2026)

- [x] T017 Pruebas de widget: sin campo Placa; Buscar deshabilitado sin Identificación ni OS; se habilita y deshabilita al escribir/borrar; Enter sin criterio no busca
- [x] T018 Comentar el filtro de placa; `FilterPanel.searchEnabled`; habilitar Buscar según los campos
- [x] T019 Reverificar el reinicio de la búsqueda tras recepcionar (spec 004, HU-3) con el flujo sin placa — 104/104 pruebas
