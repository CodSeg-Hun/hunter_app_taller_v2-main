# Tareas: 009-recepcion-tecnico-pdf

Leyenda: `[x]` hecho y verificado · `[ ]` pendiente · `[B]` bloqueado.

## v1 (06/11/2026)

- [x] T001 Verificar `RutaDocumentoFirma` en Desa (devuelve la URL; el servidor la arma aunque el PDF
  no exista) y la relación `recepcionado` ↔ PDF (OS1025141923/24 sí, OS1025141883 no)
- [x] T002 `WorkOrder.recepcionado` desde ConsultaData (sin el campo = `true`)
- [x] T003 Al tocar una O/T: recepcionada → Recepción de Taller con el acta; si no → formulario
- [x] T004 `fetchRutaActa` (API y demo) y visor `ActaPdf` (`pdfx`, zoom, 404 y *Reintentar*);
  `pdf.js` agregado a `web/index.html` para Chrome
- [x] T005 Pruebas: `test/chequeo_form_test.dart` (5 nuevas), 213/213
- [ ] T006 Revisión en el celular: OS1025141923 con PDF; OS1025141883 directo al chequeo
