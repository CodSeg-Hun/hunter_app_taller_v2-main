# Tareas: 003-recepcion-accesorios

Leyenda: `[x]` hecho y verificado · `[ ]` pendiente · `[B]` bloqueado por pregunta abierta.

## Fase 1 — Especificación

- [x] T001 Spec, plan y contrato `accesorios.openapi.yaml` (parámetros del Swagger + respuesta real)

## Fase 2 — Pruebas primero

- [x] T002 Mapeo de `observacion` y `ReceptionForm.novedadComercial` inicial
- [x] T003 `AccesoriosMapper`: pares A1/A2 + A3/A4, solo descripción, orden por código, vacíos y repetidos
- [x] T004 `ApiTallerRepository.fetchAccesorios`: parámetros, sesión, errores
- [x] T005 `ReceptionForm.cargarAccesorios`: cargando, error, reintento, vacío

## Fase 3 — Implementación

- [x] T006 Modelos (`observacion`, `Accessory.codigo`) y mapeos
- [x] T007 `fetchAccesorios` en la interfaz, el mock y el API
- [x] T008 `ReceptionForm` + disparo de la carga en el detalle
- [x] T009 UI: *Novedad Comercial* como texto; estados de la pestaña *Accesorios*

## Fase 4 — Validación

- [x] T010 `flutter test --exclude-tags live` en verde (75/75; 18 nuevas)
- [x] T011 Revisión del usuario en Chrome con la OS `1025141913` (20/10/2026)
- [B] T012 Resolver preguntas abiertas 1–4
