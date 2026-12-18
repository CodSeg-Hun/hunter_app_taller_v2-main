# Tareas: 010-observacion-recepcion-tecnico

Leyenda: `[x]` hecho y verificado · `[ ]` pendiente · `[B]` bloqueado.

## v1 (06/11/2026)

- [x] T001 Mapear el fragmento Android (`ConsultarRecepcionTecnico`) con el cuerpo de la app
- [x] T002 Enviar solo los campos de Android + `vehiculo` y `orden` (10) (antes 41, 34 vacíos → 500 en 0,1–0,3 s)
- [x] T003 *Grabar* exige la observación (campo Recepción)
- [x] T004 Pruebas: cuerpo con 8 campos (`test/chequeo_form_test.dart`), 213/213
- [x] T005 Probado en el A56 (06/11/2026): OT0000172581, "prueba desde app test" → HTTP 200
  `{"results":[{"RESULTADO":"Generada","MENSAJE":"Actualizado"}]}`. Claves: solo los campos de
  Android + `vehiculo` (idVehiculo) y `orden` (OS con prefijo).
