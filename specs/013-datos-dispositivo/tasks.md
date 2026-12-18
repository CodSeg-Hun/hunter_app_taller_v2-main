# Tareas: 013-datos-dispositivo

Leyenda: `[x]` hecho y verificado · `[ ]` pendiente · `[B]` bloqueado (backend o decisión).

- [x] T001 Rama `013-datos-dispositivo` desde `main` (`2dde295`)
- [x] T002 Comparar `poblar_datos_dispositivo` de Android con la pestaña Dispositivo
- [x] T003 Respuesta: se puso como Android y el usuario pidió quitarla; no va (30/11/2026)
- [x] T004 Estado según la primera acción conocida de todas las O/T (como Android)
- [x] T005 Ubicación sin cambios (editable, numérica y obligatoria en todos los tipos)
- [x] T006 Pruebas: Respuesta por tipo y regla de varias O/T; total 310/310 (30/11/2026)
- [x] T010 Solo se elige la Orden ("Seleccione"); su dispositivo se muestra (no se elige) y las
  O/T sin dispositivo no aparecen; tipo por prefijo LOJ/MON/SIM
- [x] T011 Switch Datos Correctos (SwDispositivo): Ubicación obligatoria, confirmación y asignación
  a la O/T; Finalizar lo exige en cada O/T con dispositivo
- [x] T012 Ordenes sin Datos Correctos; pruebas 313/313
- [ ] T007 Probar en la tablet con un dispositivo 001 y uno 002
- [B] T008 `control` = "R" y combo de SIM: el API no los envía (no se implementa)
- [x] T009 `SwDispositivo` como switch Datos Correctos de Dispositivo (bloqueado si no está
  parametrizado)
