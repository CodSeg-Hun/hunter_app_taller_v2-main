# Tareas: 014-acta-entrega-firma

Leyenda: `[x]` hecho y verificado · `[ ]` pendiente · `[B]` bloqueado (backend o decisión).

- [x] T001 `RutaDocumentoFirma` tipo REVEH con `orden` sin "OS" (como GenerarEntregaVehiculo, que crea el PDF) y el código del vehículo
- [x] T002 `RutaDocumentoFirma` tipo RECEP con `orden` **con** "OS" (sin "OS" daba 404; corregido el 01/12)
- [x] T003 Pantalla Acta de Entrega (PDF + firma + Limpiar + *Enviar acta*) **después** de GenerarEntregaVehiculo (antes el acta aún no existía)
- [x] T004 `GenerarEntregaVehiculo` con `orden` sin "OS" (la firma pasó a T010)
- [x] T005 Tras generar la salida, la búsqueda se vuelve a consultar
- [x] T006 Firma opcional en Salida (sin firma, `firma` vacía)
- [x] T009 Recepción: firma opcional en una ventana (queda en el formulario)
- [x] T010 `GenerarEntregaVehiculo` con `envio` = N y `firma` vacía; luego `GenerarDocumentoPdf`
  REVEH con la firma, con *Reintentar*
- [x] T011 Recepción: la firma sale de GuardaRecepcionNuevo; ya registrada, `GenerarDocumentoPdf`
  RECEP (solo si firmó), con *Reintentar acta*
- [x] T012 Traza `[API]`: `firma` resumida
- [x] T014 Recepción firmada en Desa (OS1025141935): GenerarDocumentoPdf RECEP "Generada" y el PDF existe
- [x] T007 Salida firmada en Desa (OS1025141936): GenerarEntregaVehiculo "Generada", el acta se ve y GenerarDocumentoPdf REVEH "Generada / Enviado"
- [B] T013 Backend: confirmar `sucursal` ("0" en Salida), `firma` vacía en REVEH y cuál de los dos PDF de entrega vale (`…_OS_…` sin firma o `…_OS_OS…` con firma)
- ~~T008 Backend: confirmar que GuardaRecepcionNuevo lee `firma`~~ (ya no aplica: la firma va en
  GenerarDocumentoPdf)
