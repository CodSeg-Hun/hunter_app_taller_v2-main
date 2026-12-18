# Tareas: 008-chequeo-formulario

Leyenda: `[x]` hecho y verificado · `[ ]` pendiente · `[B]` bloqueado por pregunta abierta.

## v1 — Consultas del formulario (29/10/2026)

- [x] T001 Validar en Desa las rutas del fragmento Android (`ConsultaOrdenes` 1–5,
  `ConsultarIncidencias`, `ConsultasGeneralesNetsuite` 7, `ConsultasGenerales` 3)
- [x] T002 `ChequeoFormMapper` y modelo `DetalleChequeo`
- [x] T003 `fetchDetalleChequeo` / `fetchDispositivoChequeo` (API con timeout de 45 s, y demo)
- [x] T004 `ChequeoFormState.cargar()` y pestañas: Vehículo, Cliente, Dispositivo, Ordenes,
  Servicios, historial en Motivo; progreso y *Reintentar*
- [x] T005 Pruebas: `test/chequeo_form_test.dart` (14), `flutter test --exclude-tags live` 201/201
- [x] T006 Prueba en vivo de solo lectura: `test/live/chequeo_form_live_test.dart` (SC-002)
- [B] T007 Verificar la fila de `ConsultarIncidencias` con una OS que tenga incidencias (pregunta 1)
- [ ] T008 Revisión del usuario en el celular (SC-003)

## v2 — POST provisionales, GPS y códigos (30/10/2026)

- [x] T009 GPS real (`geolocator`, permisos Android/iOS) en lugar de coordenadas fijas
- [x] T010 Estados con código (`ItemCombo`) para Grabatrabajos
- [x] T011 `RecepcionDocumentoTecnico` en *Grabar* de la recepción del técnico
- [x] T012 `Grabatrabajos` en *Finalizar chequeo* (lo desconocido vacío)
- [x] T013 Ventanas "JSON a enviar" y "Respuesta del servidor" comunes a todos los POST
- [ ] T014 Probar en el celular y, con las respuestas, completar los campos vacíos
- [x] T015 Fotos del chequeo: `POST /ImagentoServer` (`FotoDTO`, origen `"CHE"`, una por foto) y
  luego `GET /EnviarEmailFoto` (09/11/2026)
- [x] T016 Motivo › *Enviar* con `GrabaIncidencia`: catálogo real (opción 6) y caja **Comentario**
  que va en `id2`
- [x] T017 Grabatrabajos: `idtecnico`/`idsupervisor` con código de Netsuite, `ubicacion` del
  dispositivo, comentario de la O/T si no se escribe; timeout 120 s
- [x] T018 Pestaña Dispositivo con la lógica de Android (`poblar_datos_dispositivo`): tipo 001/002 y
  combo Estado según `accion` de la opción 2
- [x] T019 *Finalizar chequeo* deshabilitado sin datos de vehículo y cliente; al grabar, la búsqueda
  de Chequeo se limpia
- [x] T023 Revisión contra el original (27/11/2026): sin **Año** en Vehículo; sin **Respuesta** en
  Dispositivo; **Ubicación** la escribe el técnico (solo números), obligatoria con dispositivo y va
  en `ubicacion` de Grabatrabajos; en Ordenes, sin Estado O/T, Grupo, Observaciones, Novedades ni
  Fecha trabajo
- [x] T024 Chequeo por O/Servicio (27/11/2026): título con la OS, combo de O/T en Ordenes (cada una
  con su Estado, Comentario y Datos Correctos) y un Grabatrabajos por O/T al finalizar
- [x] T025 Dispositivo por O/T (27/11/2026): cada O/T con su dispositivo, estado, Ubicación y
  regla de Android; porcentaje con 3 puntos de la OS + 3 por O/T
- [x] T027 Ordenes sin combo (30/11/2026): todas las O/T una debajo de otra, separadas por una línea
- [x] T026 Motivo revisado contra el original (30/11/2026): se deja como está (Comentario, Historial
  de incidencias y 🗑)
- [x] T020 Revisión senior (09/11/2026): fotos por referencia y bloqueadas al subir, `_enviando`
  siempre se libera, sin Atrás durante envíos, Ubicación al cambiar de dispositivo, aviso de fotos sin
  subir, base64 una sola vez, reintento solo del catálogo de Motivo
- [x] T022 Tras *Finalizar*, el listado repite la misma consulta: si la O/T ya no aparece →
  «Chequeo registrado»; si sigue → «No se chequeó correctamente» (09/11/2026)
- [ ] T021 **Pendiente (más adelante):** Vid/Ip se editan (acción 011) pero Grabatrabajos no tiene
  campo para ellos: no se envían. Definir el campo con el backend. Además: `control == "R"`, combo de
  SIM (tipo 002) y nombre real de `entregaDirecta`
