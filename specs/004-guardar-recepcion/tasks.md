# Tareas: 004-guardar-recepcion

Leyenda: `[x]` hecho y verificado · `[ ]` pendiente · `[B]` bloqueado por pregunta abierta.

## Fase 1 — Especificación

- [x] T001 Spec (borrador), mapeo propuesto y contrato `guardar-recepcion.openapi.yaml` (del Swagger)

## Fase 2 — Pruebas primero

- [x] T002 `RecepcionDto`: 41 campos en orden del Swagger, valores de sesión/orden/formulario, accesorios
- [x] T003 `ApiTaller.post`: Bearer y reintento único ante 401
- [x] T004 `guardarRecepcion` en el API (POST con el JSON) y en el demo (no envía)

## Fase 3 — Implementación

- [x] T005 `ServiceOrder` con `empresaId` y `sucursalId`; `ApiClient` conserva respuestas `text/plain`
- [x] T006 `RecepcionDto` + `ApiTaller.post` + `TallerRepository.guardarRecepcion`
- [x] T007 Ventana "JSON a enviar" (Copiar / Cancelar / Enviar) y log en debug
- [x] T008 Envío con estados (enviando, éxito, error)

## Fase 3b — Limpieza tras guardar (HU-3)

- [x] T012 Pruebas de widget: guardado exitoso devuelve `true`; la búsqueda se limpia; sin guardar se conserva
- [x] T013 El detalle devuelve el resultado y la búsqueda se limpia (verificado: sin el cambio, la prueba falla)

## Fase 4 — Validación

- [x] T009 `flutter test --exclude-tags live` en verde (99/99: 17 unitarias + 7 de widget de esta spec)
- [x] T010 Mapeo corregido con el JSON real del usuario (cliente, orden, *Net, customer, fecha dd-MM-yyyy)
- [x] T011 Envío real a Desa desde la app: **OK**, hecho por el usuario el 20/10/2026
- [ ] T014 ⏳ **Pendiente:** envío de las fotos en base64 a su ruta (spec 005, pregunta 7)
- [x] T015 Campo `tecnico` con el usuario del login en mayúsculas (25/11/2026)
- [ ] T016 ⏳ Confirmar `tecnico` con un guardado real en Desa
- [x] T017 Con `MODO_DEBUG`, `email` y `correo` = `daristega@carsegsa.com` (25/11/2026)
- [x] T018 Observaciones vacías: odómetro, combustible, llave y controles → `1` (antes `0`, cambiado el 02/12/2026); fecha y hora → las del teléfono al guardar (27/11/2026)
