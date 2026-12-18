# Especificación: Formulario de Chequeo — consultas contra ApiTaller

| Campo | Valor |
|---|---|
| Id | 008-chequeo-formulario |
| Rama | `main` |
| Estado | En curso — consultas implementadas y verificadas en Desa (29/10/2026); falta revisión en el celular (T008) |
| Depende de | [007](../007-chequeo-consultas/spec.md) (lista de Chequeos, `idOrdenServicio` de la fila) |
| Versión | 1 (29/10/2026) |

## Contexto

El formulario de Chequeo (`lib/screens/chequeo/chequeo_form_screen.dart`) se abre al tocar una O/T en
Chequeo › Chequeos (Recepción de Taller → Con/Sin Novedad → Grabar). Hasta esta spec sus pestañas
mostraban datos de ejemplo. Código Android compartido por el usuario (29/10/2026):

```java
ordenes.resordenservicio    = ws.ConsultarOrdenServicio(args[0], "1", ""); // ConsultaOrdenes
ordenes.resordentrabajo     = ws.ConsultarOrdenServicio(args[0], "2", "");
ordenes.resincidencias      = ws.ConsultageneralNetsuite("6");             // ConsultasGeneralesNetsuite
ordenes.resestado_disp      = ws.ConsultageneralNetsuite("7");
ordenes.resestadoorden      = ws.Consultageneral(3, 0, "", "");            // ConsultasGenerales
ordenes.resdispositivos     = ws.ConsultarOrdenServicio(args[0], "4", "");
ordenes.reshistincidencias  = ws.ConsultarIncidencias(args[0]);
ordenes.resservicios        = ws.ConsultarOrdenServicio(args[0], "3", "");
resdispositivos             = ws.ConsultarOrdenServicio(orden, "5", dispositivo);
```

`args[0]` = `datOrdenIdNetsuite` = **`idOrdenServicio`** de la fila (con el número de OS el servidor
tarda más de 30 s).

## Alcance

| # | Elemento | Estado |
|---|---|---|
| A1 | Pestañas Vehículo y Cliente desde `ConsultaOrdenes` opción 1 | Hecho |
| A2 | Pestaña Ordenes: datos de la O/T (opción 2) y combo Estado (`ConsultasGenerales` opción 3) | Hecho |
| A3 | Pestaña Servicios desde la opción 3 | Hecho |
| A4 | Pestaña Dispositivo: combo (opción 4), datos (opción 5) y Estado (`ConsultasGeneralesNetsuite` opción 7) | Hecho |
| A5 | Pestaña Motivo: historial de `ConsultarIncidencias` | Hecho (forma de la fila sin verificar, pregunta 1) |

**Alcance inicial (29/10/2026):** solo las consultas. **Ampliado el 09/11/2026** (ver
[tasks.md](tasks.md) T015–T020 y la bitácora en `HISTORIAL.md`): guardado con `Grabatrabajos`,
Motivo con `GrabaIncidencia` (catálogo real), fotos con `POST /ImagentoServer` + `EnviarEmailFoto`,
recepción del técnico (`RecepcionDocumentoTecnico`) y la pestaña Dispositivo según Android.

## Contrato (verificado en Desa, OS1025141883 / idOrdenServicio 3454477)

Contrato: [`contracts/chequeo-formulario.openapi.yaml`](contracts/chequeo-formulario.openapi.yaml).

Todos `GET` con Bearer; `ConsultaOrdenes` con timeout de 45 s (opciones 2 y 4 tardaron 8–11 s).

| Ruta | Parámetros | Respuesta |
|---|---|---|
| `ConsultaOrdenes` op. 1 | `ordenServicio`=idOrdenServicio, `opcion`, `dispositivo`="", `subsidiaria` | `results[1]`: placa, motor, chasis, marca, modelo, color, anio, cliente, identificacion, direccion, telefono, contacto, comentario, `vehiculo` (texto) |
| op. 2 | igual | `results[]` por O/T: ordentrabajo, estadoOT, producto, grupo, **dispositivo**, tipodispositivo, fechatrabajo, horatrabajo, novedades, observaciones |
| op. 3 | igual | `results[]`: idservicio, nombreservicio, servicioami, grupo |
| op. 4 | igual | `results[]` {codigo, descripcion}: `0 NINGUN` (código numérico) + `MON - HUNTERJORGERF1` |
| op. 5 | `dispositivo` = código de la op. 4 | `results[1]`: serie, unidad, modelo, vid, ip, simcard, ubicacion, servidor, firmware, script, apn, imei, celular… |
| `ConsultasGeneralesNetsuite` | `opcionWs=7`, `subsidiaria` | 12 estados: 001 INSTALADO … 012 REGULARIZACIÓN |
| `ConsultasGenerales` | `usuario`, `opcionWs=3`, `incidencia=0`, `dispositivo=""`, `tipoDispositivo=""`, `subsidiaria` | `respuesta[]`: ASIGNADO, REVISADO, TRABAJANDO, NOVEDAD, FINALIZADO, SIN DESCRIPCION |
| `ConsultarIncidencias` | `ordenServicio`=idOrdenServicio, `subsidiaria` | Sin incidencias: **HTTP 400** `"Error, No se existen datos, Verificar"` → la app lo toma como lista vacía |

## Mapa: dónde se llama cada una

Pantalla (`initState` → `ChequeoFormState.cargar()`) → `fetchDetalleChequeo()` en
`lib/repositories/api_taller_repository.dart` → `ChequeoFormMapper`
(`lib/repositories/chequeo_form_mapper.dart`). Las 7 consultas van en paralelo; luego la opción 5 con
el dispositivo de la O/T (o el primero de la orden). Cambiar el combo Dispositivo →
`elegirDispositivo()` → `fetchDispositivoChequeo()` (opción 5). Modo demo: `MockTallerRepository`
devuelve los datos de ejemplo de antes.

## v2 (30/10/2026) — POST provisionales, GPS y códigos

Pedido del usuario: que los POST **lleguen al servidor** con lo que se sabe y **vacío lo que falta**;
con la respuesta se verá qué completar. Antes de cada POST se abre la ventana "JSON a enviar"
(`lib/widgets/json_preview_dialog.dart`) y después la ventana "Respuesta del servidor"
(`lib/widgets/respuesta_dialog.dart`) con el código HTTP y el cuerpo recibido.

| Pantalla / botón | POST | Cuerpo |
|---|---|---|
| Recepción del técnico › *Grabar* | `RecepcionDocumentoTecnico` | `GuardarRecepcionDTO` (41 campos): `usuario`, `clienteNet`=idCliente, `ordenNet`=idOrdenServicio, `opcion`="7", `cliente`=identificación (❓), `taller`, `comentario`, `subsidiaria`; el resto vacío |
| Formulario › *Finalizar chequeo* | `Grabatrabajos` | `GuardarTrabajoDTO` en el orden de `ws.Graba_trabajos(...)`: `idtecnico`=usuarioId, `estadodispositivo`/`estadotrabajo` = **códigos**, `comentario`, `idordentrabajo`, `serie`, `ordenservicio`=idOrdenServicio, `latitud`/`longitud` = **GPS real**, `ordentrabajo`=OT…, `subsidiaria`, `usuario`. `ubicacion` = la que **escribe el técnico** en la pestaña Dispositivo (solo números, obligatoria si hay dispositivo; viene llena con la del servidor). **Vacíos:** `idsupervisor` (como Android), `servicio`, `servcomentario`, `sensors`, `orden`, `archivobit`, `origen`, `secuencial` |

- **GPS:** `lib/core/ubicacion.dart` (`geolocator`); se pide el permiso al abrir el formulario y se
  lee de nuevo al finalizar. Sin GPS o sin permiso, el motivo aparece en la ventana del JSON.
- **Estados:** el combo muestra el texto y se guarda el código (`1`, `S`…).
- Pendiente (otra iteración): fotos del chequeo (`"CHE"`, método por confirmar) y
  `EnviarEmailFoto` (GET que envía un correo).

## Requisitos funcionales

| Id | Requisito |
|---|---|
| FR-001 | `ConsultaOrdenes` y `ConsultarIncidencias` usan `idOrdenServicio`; sin él, no se consulta y se avisa. |
| FR-002 | `ConsultarIncidencias` 400 "No se existen datos" = sin incidencias; otro error se muestra. |
| FR-003 | Opción 5 con el dispositivo de la O/T; combo solo si la orden tiene más de uno. "NINGUN" (0) no se muestra. |
| FR-004 | Mientras carga: barra de progreso; error: aviso con *Reintentar*. |
| FR-005 | Modo demo sin cambios. |
| FR-006 | v1 solo lectura; v2 escribe con `Grabatrabajos` y `RecepcionDocumentoTecnico`, siempre tras la ventana "JSON a enviar". |

## Preguntas abiertas

1. [NEEDS CLARIFICATION] `ConsultarIncidencias`: ninguna de las 10 OS de prueba tiene incidencias y el
   Swagger no documenta la fila (`IncidenciaResp` sin campos). Se muestran los valores de cada fila
   unidos con " · ". Pedir una OS con incidencias.
   **11/11/2026:** las OS 3465123 y 3465226 responden **HTTP 200 `{}`** (las sin incidencias dan 400):
   sí tienen incidencias, pero `IncidenciaResp` (`additionalProperties: false`, sin propiedades) no
   serializa nada. **Bloqueado por backend:** agregar los campos a `IncidenciaResp`. Mientras tanto la
   app muestra "La orden tiene incidencias, pero el servicio no envía el detalle."
2. [NEEDS CLARIFICATION] Estado inicial de los combos: se usa el primero del catálogo. ¿Debe
   iniciar en el estado actual de la O/T (`codigoestado` "O" de la opción 2 no está en la lista
   S/D/B/F/I/H)?
3. ⚠️ Desa ≠ producción en parámetros de `ConsultasGeneralesNetsuite` (ver spec 007).

## Criterios de éxito

- SC-001: `flutter test --exclude-tags live` en verde (14 pruebas nuevas en `test/chequeo_form_test.dart`).
- SC-002: `flutter test test/live/chequeo_form_live_test.dart` (solo lectura) — verificado 29/10/2026:
  NISSAN XTRAIL 2015 AZUL, OT0000172421 O - PROCESANDO, 2 servicios, dispositivo MON - HUNTERJORGERF1,
  12 + 6 estados, 0 incidencias, ~11 s.
- SC-003: En el celular, Chequeos → FRANKLIN JARAMILLO + OS 1025141883 → OT0000172421 → formulario
  con esos datos en cada pestaña.
