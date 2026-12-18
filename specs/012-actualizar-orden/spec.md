# Especificación: Auditoría de la orden (`ActualizarOrden`)

| Campo | Valor |
|---|---|
| Id | 012-actualizar-orden |
| Rama | `012-actualizar-orden` |
| Estado | Implementada y probada en Desa con CHE (30/11/2026) |
| Origen | Pedido del usuario (27/11/2026): "por cada evento del post que se realice la tablet debe consumir esto; nos sirve para una auditoría" |

## Qué hace

Cada vez que la tablet **graba algo bien** de una orden, envía `POST /ActualizarOrden` con:

```json
{
  "subsidiaria": "2",
  "ordenid": "3465226",
  "orden": "OS1025141924",
  "estado": "REC",
  "accion": "orden"
}
```

| Campo | Origen |
|---|---|
| `subsidiaria` | Subsidiaria del login (`Ecuador` = 2) |
| `ordenid` | Id de la orden de servicio (`idOrdenServicio`) |
| `orden` | OS con prefijo (`OS1025141924`) |
| `estado` | Etapa del evento (tabla siguiente) |
| `accion` | Siempre `"orden"` |

## Eventos

| `estado` | Etapa | Cuándo se envía |
|---|---|---|
| `REC` | Recepción | `GuardaRecepcionNuevo` grabó (o, tras un error, la consulta confirmó que quedó registrada) |
| `ASG` | Asignación | `GuardartecnicoAsignadoSysHunter` grabó; **una por OS** aunque se graben varias de sus O/Trabajo |
| `CHE` | Chequeo | Cada escritura que salió bien: recepción del técnico (`RecepcionDocumentoTecnico`), Novedad (`GrabaIncidencia`), Motivo (`GrabaIncidencia`), fotos y correo (`ImagentoServer` + `EnviarEmailFoto`, una al final). **Finalizar (`Grabatrabajos`) no la envía** (desactivado el 30/11/2026, pedido del usuario) |
| `SAL` | Salida de vehículo | `GenerarEntregaVehiculo` grabó |
| `TEC` | Control de calidad — técnico | Se subieron todas las fotos pendientes (`ImagentoServerRecepcion` CDC), una al final |
| `CCS` | Control de calidad — supervisor | *Aprobar* (`GuardarCabecera`) grabó |
| `EJC` | Ejecutar comando | `EjecutarComando` respondió bien |

`GrabaIncidencia`, `EnviarEmailFoto` y `GenerarEntregaVehiculo` son GET que escriben: cuentan como
evento (sin `GenerarEntregaVehiculo` no habría `SAL`).

## Reglas

- **Solo tras un guardado que salió bien.** No se envía si el guardado falla, si se cancela en la
  vista previa, si la recepción ya estaba registrada ni en modo demo (sin API).
- **En segundo plano:** no se espera la respuesta, no hay vista previa del JSON ni mensajes en
  pantalla. La respuesta no se usa.
- **No lanza:** si falla, el guardado ya hecho no se afecta; queda la traza `[API]` y la línea
  `[ActualizarOrden] … no se registró` en el logcat (debug o `MODO_DEBUG`).
- **Fuera del circuit breaker:** sus fallos no cuentan para el breaker ni lo consultan, para que una
  falla de esta ruta no bloquee los guardados reales. Usa el token en caché (si hay que pedir token y
  el circuito está abierto, no se envía).
- Timeout de 45 s (`timeoutEscritura`), sin reintentos ni cola: **sin conexión en ese momento, el
  registro se pierde**.

## Código

- `TallerRepository.actualizarOrden` y `EventoOrden` (`lib/repositories/taller_repository.dart`).
- Implementación al final de `lib/repositories/api_taller_repository.dart`; en
  `MockTallerRepository` no hace nada.
- `ApiClient.send`/`post` y `ApiTaller.post` aceptan `usarBreaker` (por defecto `true`).
- Puntos de llamada: `envio_recepcion.dart`, `asignacion_state.dart`, `chequeo_recepcion_screen.dart`,
  `chequeo_screen.dart`, `chequeo_form_screen.dart` (`_enviarConVistaPrevia`, común a Motivo, Fotos y
  Finalizar), `salida_screen.dart` y `control_calidad_screen.dart` (Técnico, Supervisor, Entrega).
- Pruebas: `test/actualizar_orden_test.dart`.

## Pendiente

- Respuesta real (30/11/2026, CHE): `{"results":{"id":"3469646","orden":"OS1025141933","estado":"11","mensaje":"Modificado........"}}`.
  Confirmar con el backend que `estado` "11" es su código de CHE. Tardó 40 s la primera vez (en
  paralelo con las consultas del formulario) y 6 s la segunda.
- Si la auditoría debe estar completa aunque no haya conexión, agregar una cola con reintento.

## Documentos relacionados

- [`contracts/actualizar-orden.openapi.yaml`](contracts/actualizar-orden.openapi.yaml)
- `tasks.md`: avance de esta spec.
- `../../BITACORA.md`
