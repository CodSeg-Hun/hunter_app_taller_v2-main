# Tareas: 012-actualizar-orden

Leyenda: `[x]` hecho y verificado · `[ ]` pendiente · `[B]` bloqueado (backend o decisión).

- [x] T001 Rama `012-actualizar-orden` desde `main`
- [x] T002 `EventoOrden` (REC, ASG, CHE, SAL, TEC, EJC, CCS) y `TallerRepository.actualizarOrden`
- [x] T003 `POST /ActualizarOrden` en `ApiTallerRepository`: no lanza, fuera del circuit breaker
  (`usarBreaker` en `ApiClient`/`ApiTaller`); no-op en el mock
- [x] T004 REC al grabar la recepción (también si se verificó tras un error); no si ya estaba
- [x] T005 ASG una por OS al guardar la asignación
- [x] T006 CHE en recepción del técnico, Novedad, Motivo y fotos + correo; **no** en Finalizar
  (desactivado el 30/11/2026)
- [x] T007 SAL al generar la salida
- [x] T008 TEC al subir todas las fotos del técnico de Calidad
- [x] T009 CCS al aprobar (Supervisor)
- [x] T010 EJC al ejecutar un comando
- [x] T011 Pruebas `test/actualizar_orden_test.dart`; total 301/301 (27/11/2026)
- [x] T012 Probado en la tablet contra Desa (30/11/2026): 2 veces CHE tras *Grabar* la recepción del
  técnico (OS1025141933, id 3469646): HTTP 200 en 40 s y 6 s
- [B] T013 Backend: la respuesta trae `estado` "11" para CHE; confirmar que es su código interno
- [ ] T014 Decidir si hace falta una cola con reintento para cuando no hay conexión
