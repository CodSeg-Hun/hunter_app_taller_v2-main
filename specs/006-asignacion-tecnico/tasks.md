# Tareas: 006-asignacion-tecnico

Leyenda: `[x]` hecho y verificado · `[ ]` pendiente · `[B]` bloqueado por pregunta abierta.

## v1 — Consulta y combos (27/10/2026)

- [x] T001 Spec y contrato `asignacion-tecnico.openapi.yaml`
- [x] T002 Prueba real en Desa (supervisor 1617, OS1025141913): forma de `ConsultaSupervisor` y
  `ConsultatecnicoAsignar` (2, 4, 6, 24); comportamiento de OS, fechas y taller
- [x] T003 Pruebas: mapper de `ConsultaSupervisor` (fila → `WorkOrder` con ids; `S`/`N` → bool;
  agrupado por OS; lista vacía)
- [x] T004 Pruebas: parámetros (`OS`+número / `"0"`, nunca `"OS"`; fechas `dd/MM/yyyy`; `opcion` 7/23)
- [x] T005 Pruebas: combos (SIN ASIGNAR primero, descripciones recortadas)
- [x] T006 Modelo: ids del guardado en `WorkOrder`; `Technician` y talleres con código
- [x] T007 `ApiTallerRepository`: `fetchTalleresAsignacion`, `fetchTecnicosAsignar` y
  `fetchAsignacion` contra el API (Chequeos sigue con `fetchWorkOrders` de ejemplo); el modo demo
  sigue con datos de ejemplo
- [x] T008 Pantalla: combos reales, taller por defecto del login, filtro *O/S Recepcionada* → `opcion`
- [x] T009 `flutter test --exclude-tags live` en verde (165/165; 22 nuevas en `test/asignacion_test.dart`)
- [ ] T010 Revisión del usuario en Chrome con `config/desa.json` (SC-002, SC-003)

## v2 — Guardar la asignación

- [ ] T011 Confirmar con backend los valores provisionales: `opcion` = "8" ✅ (30/10/2026), `guardaTecnico`,
  campos Netsuite = ids de ConsultaSupervisor, comentario técnico (preguntas 1–3)
- [x] T012 Pruebas y envío de `GuardartecnicoAsignadoSysHunter` por O/Trabajo (29/10/2026; 5 pruebas
  nuevas en `test/asignacion_test.dart`, 187/187)
- [x] T013 Prueba real (05/11/2026, A56): OT0000172422 → HECTOR ALAY (2402) **guardada**. Respuesta HTTP 200
  `[{"CODIGO":"3","MENSAJE":"TURNO YA FUE ASIGNADO AL TECNICO","HORA":"08:00","TURNO":"1303926"}]`.
  Claves: `opcion` 8, `grupo` = familia, `usuario` = UsuarioNet sin ".0"; los `…Netsuite` con los mismos ids sirven.
