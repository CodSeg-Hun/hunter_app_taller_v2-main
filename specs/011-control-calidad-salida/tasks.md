# Tareas: 011-control-calidad-salida

Leyenda: `[x]` hecho y verificado · `[ ]` pendiente · `[B]` bloqueado (backend o decisión).

## Salida de Vehículos

- [x] T001 Volver a mostrar Calidad y Salida en el menú (`app_sections.dart`)
- [x] T002 Lista con `ConsultaRecepcionGeneral` opción 8 y contadores con opción 9, con `subsidiaria`
  (`salida_mapper.dart`, `test/salida_test.dart`)
- [x] T003 Etapa por el texto de `TIPO`/`TIP`; etapa Aprobación. Confirmado "CONTROL CALIDAD" (25/11)
- [x] T004 *Generar Salida* solo en Control, con el mensaje de Android → `GenerarEntregaVehiculo`
- [x] T005 Busca solo con *Buscar*; Fecha Inicio libre y Fecha Final fija en hoy
- [x] T006 Sin desborde en horizontal (`test/horizontal_test.dart`)
- [ ] T007 Probar *Generar Salida* con OS1025141809/OS1025141924 en Control (genera el acta real)
- [B] T008 Backend: opción 9 cuenta órdenes que la opción 8 no devuelve; opción 8 vacía responde
  `{"results":}`

## Control de Calidad — Técnico

- [x] T009 Buscar por OS: `ConsultarDatosControlNetsuite` opción 3 → opciones 1 y 2 con `vehiculo`
- [x] T010 Lista de O/Servicio y cabecera como la pantalla original
- [x] T011 *Guardar chequeo* sube las fotos CDC con el id de la orden (`ImagentoServerRecepcion`)
- [x] T012 "No existen Datos" si la orden no viene (lógica de Android)

## Control de Calidad — Supervisor

- [x] T013 `ConsultarDatosControl` 1, 2 y 5 y `ConsultarComando` opción 2 al elegir la OS
- [x] T014 Combo solo BUENO/MALO (sin 000); todo empieza en "Seleccione"
- [x] T015 Lógica de control de Android: si falta algún dato, "No puede continuar en el proceso
  faltan datos" y sin *Aprobar*
- [x] T016 *Aprobar* = `GuardarCabecera` con los listados de los parámetros en MALO; limpia la
  pantalla al grabar
- [ ] T017 Probar *Aprobar* con una OS con todos los datos (escribe en Desa)
- [B] T018 Backend: `GuardarCabecera` respondió 500 con listados vacíos (23/11)
- [B] T019 Backend: la foto de `ConsultarDatosControl` 5 vuelve en MAYÚSCULAS; opciones 1 y 5 pasaron
  a 400 "No se existen datos" el 24/11 15:41
- [B] T020 *Rechazar* no tiene ruta en el API (solo avisa)

## Control de Calidad — Entrega

- [x] T021 Comandos de `ConsultarComando` opción 2 en *Detalle del Servicio*
- [x] T022 Tocar un servicio → confirmación de Android → `EjecutarComando` (unidad real); `result`
  debajo del servicio
- [x] T023 Quitar *Registrar entrega* (Android no lo tiene)
- [ ] T024 Probar un comando en la unidad (con DESBLOQUEAR a mano)
- [ ] T025 Opción B (marcar varios y enviar con un botón, con aviso de cuál se ejecuta y qué
  respondió): solo si el usuario la pide

## General

- [x] T026 Sin datos de mock en pantallas conectadas; mensajes simples al usuario
- [x] T027 Borrar el código que quedó sin uso (traza en pantalla, copias con mock, `DatoMock`)
- [x] T028 Pruebas: 289/289 (25/11/2026)
- [x] T030 Calificar Productos con varias O/T (30/11/2026): la opción 2 repite los 10 parámetros por
  item; cada parámetro se muestra una vez y su calificación vale para todas (OS1025141933, 3 O/T)
- [ ] T029 Decidir A1–A13 de la revisión contra el original (ver BITACORA.md)
