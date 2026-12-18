# Especificación: Acta de entrega con la firma del cliente (Salida)

| Campo | Valor |
|---|---|
| Id | 014-acta-entrega-firma |
| Rama | `013-datos-dispositivo` (se trabajó junto con la 013) |
| Estado | Implementada (30/11/2026); la firma pasa a `GenerarDocumentoPdf` (01/12/2026). Probada en Desa el 01/12: recepción firmada OS1025141935 y salida firmada OS1025141936. Recepción de mostrador alineada al flujo de Salida (02/12/2026) |
| Origen | Pedido del usuario (30/11/2026): "RutaDocumentoFirma para visualizar el acta de Entrega y poder tomar la firma del cliente debes enviar el tipo REVEH, en el campo orden 1212124545 y vehículo el código" |
| Cambio | Pedido del usuario (01/12/2026): la firma se toma en base64, no se guarda en el servidor y se envía en `GenerarDocumentoPdf` (POST) con `tipo` RECEP o REVEH; `GenerarEntregaVehiculo` con `envio` = N |
| Cambio | Pedido del usuario (02/12/2026): "en recepción debe de visualizar el pdf y luego firmar y luego afectar para que salga el pdf con la firma, el comportamiento similar a las firmas de entrega" — la Recepción de mostrador deja de firmar antes de `GuardaRecepcionNuevo` y pasa a hacerlo después, viendo el acta, como Salida |

## Flujo en Salida de Vehículos

1. En una OS en **Control**, *Generar Salida*: confirmación de Android ("Desea Generar la
   Salida…"), JSON en modo debug y `GET /GenerarEntregaVehiculo` con **`envio` = N**, `firma`
   vacía y `orden` sin "OS". Esto crea el acta de entrega sin enviarla.
2. Si salió bien, se abre **Acta de Entrega · OS…** (sin volver atrás: la salida ya está generada):
   - El PDF del acta: `GET /RutaDocumentoFirma` con `tipo` = **`REVEH`**, `orden` **sin "OS"**
     (igual que en `GenerarEntregaVehiculo`) y `vehiculo` = código del vehículo (`VEH`).
   - **Firma del cliente (opcional)**: recuadro donde firma con el dedo, con *Limpiar*, y
     *Enviar acta*.
3. **`POST /GenerarDocumentoPdf`** con `tipo` = **`REVEH`** y la firma (vacía si no firmó). Si
   falla, se ofrece *Reintentar*.
4. La búsqueda **se vuelve a consultar**: la OS ya no sigue en Control.

Antes (30/11) el acta se mostraba **antes** de `GenerarEntregaVehiculo` y no se veía: el acta de
entrega no existe hasta generar la salida (OS1025141936, 404 en todas las variantes).

**Nombre del PDF:** el servidor lo arma con "OS_" + la `orden` que recibió quien lo generó, y
`RutaDocumentoFirma` debe recibirla igual. `GenerarEntregaVehiculo` (sin "OS") crea
`Acta_Entrega_Vehiculo_1046750_OS_1025141936.pdf` (probado en Desa el 01/12); el de la 1025141933
(`…_OS_OS1025141933.pdf`) se generó el 30/11 cuando aún iba con "OS".

La firma se exporta a la **mitad del tamaño en pantalla** (fondo blanco, trazo negro) para que viaje
más rápido.

## `GenerarDocumentoPdf` (POST, cuerpo JSON `GenerarPDF_DTO`)

| Campo | Recepción (RECEP) | Salida (REVEH) |
|---|---|---|
| `usuario` | `usuarioId` de la sesión | igual |
| `cliente` | cédula/RUC | `CLI` |
| `orden` | OS **con** "OS" (`OS1025281303`) | `OS` + `ORDENET` |
| `vehiculo` / `vehiculoNetsuite` | id del vehículo | `VEH` |
| `sucursal` | `sucursalid` de la OS ("0" si viene vacía) | "0" (la lista no la trae) |
| `firma` | PNG base64 | PNG base64 o vacía |
| `ordenNetsuite` | `idOrdenServicio` (`6890001`) | `ORDE` |
| `subsidiaria` | de la sesión | igual |

Ejemplo del usuario: `usuario=3179&cliente=1759551516&orden=OS1025281303&vehiculo=1317691&sucursal=0&firma=…&ordenNetsuite=6890001&vehiculoNetsuite=1317691&subsidiaria=21&tipo=RECEP`.

## Recepción de mostrador: ver el acta y firmar (como Salida)

Antes (30/11–01/12) la firma se tomaba **antes** de enviar, en la pestaña de datos, sin ver el PDF.
Pedido del usuario (02/12/2026): mismo comportamiento que Salida — ver el acta primero, firmar
después, "afectar" (`GenerarDocumentoPdf`) al final para que el PDF salga con la firma.

1. *Finalizar recepción* → ventana de envío (fotos + `POST /GuardaRecepcionNuevo`), igual que antes;
   ya no incluye ningún paso de acta/firma.
2. Si la recepción quedó registrada (no `yaRegistrada`, que no tiene acta nueva que firmar), se abre
   **Acta de Recepción · OS…** (`ActaRecepcionScreen`, sin volver atrás, igual que
   `ActaEntregaScreen` de Salida):
   - El PDF del acta: `GET /RutaDocumentoFirma` tipo `RECEP`, `orden` **con "OS"** y `vehiculo` =
     `idVehiculo` de la O/Servicio (`fetchRutaActaRecepcionMostrador`).
   - **Firma del cliente (opcional)**: recuadro con *Limpiar* y *Enviar acta*.
3. **`POST /GenerarDocumentoPdf`** con `tipo` = `RECEP` y la firma (vacía si no firmó). Si falla, se
   ofrece *Reintentar*.
4. Se vuelve al listado (igual que antes).

`ReceptionForm` ya no tiene campo `firma`; `EnvioRecepcion` ya no conoce el acta (solo fotos +
`GuardaRecepcionNuevo`). La firma y `GenerarDocumentoPdf` quedaron en
`reception_detail_screen.dart` (`_generarActa`), espejo de `salida_screen.dart`.

## Acta de recepción

`RutaDocumentoFirma` tipo `RECEP` (Chequeo › Recepción de Taller) envía `orden` **con "OS"**
(`OS1025141935`), porque ese PDF lo genera `GenerarDocumentoPdf` con "OS":
`Acta_Recepción_Vehículo_645107_OS_OS1025141935.pdf`. El 30/11 se había cambiado a sin "OS" y la
ruta apuntaba a `…_OS_1025141935.pdf`, que no existe (404): en Chequeo no salía el acta (probado en
Desa el 01/12).

## Riesgos y pendientes

- **`sucursal`:** Salida no la trae y va "0" (como el ejemplo); confirmar con el backend.
- **Salida sin firma:** igual se llama a `GenerarDocumentoPdf` (con `envio` N es quien envía el
  acta); confirmar que acepta `firma` vacía.
- **Dos archivos del acta de entrega:** `GenerarEntregaVehiculo` (sin "OS") crea
  `…_OS_1025141936.pdf` (sin firma, el que ve el cliente) y `GenerarDocumentoPdf` (con "OS") crea
  `…_OS_OS1025141936.pdf` (con firma). Confirmar con el backend cuál vale o si `orden` debe ir igual
  en los dos.

## Código

- `lib/screens/salida/acta_entrega_screen.dart` y `lib/screens/reception/acta_recepcion_screen.dart`
  (pantallas, misma forma) y `lib/widgets/firma_pad.dart` (firma).
- `lib/widgets/acta_pdf.dart`: el visor recibe la función que trae la ruta (recepción o entrega).
- `ApiTallerRepository.fetchRutaActa` (Chequeo) / `fetchRutaActaRecepcionMostrador` (mostrador) /
  `fetchRutaActaEntrega` (`_rutaDocumento`), `generarSalida(r)` y `generarDocumentoPdf(dto)`;
  `SalidaMapper.generar` y `DocumentoPdf.deOrden` (`lib/repositories/documento_pdf.dart`).
- Recepción de mostrador: `_generarActa` en `reception_detail_screen.dart` (espejo de
  `salida_screen.dart`), tras la ventana de envío (`EnvioRecepcion`, sin acta).
- Pruebas: `test/acta_entrega_test.dart`, `test/salida_test.dart`, `test/envio_recepcion_test.dart`,
  `test/guardar_recepcion_test.dart`, `test/recepcion_flujo_test.dart`, `test/chequeo_form_test.dart`.

## Documentos relacionados

- [`contracts/acta-entrega.openapi.yaml`](contracts/acta-entrega.openapi.yaml)
- `tasks.md`
- `../011-control-calidad-salida/spec.md` (Salida)
- `../../BITACORA.md`
