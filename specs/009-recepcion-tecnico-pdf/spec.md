# Especificación: Recepción del técnico — visor del acta (PDF)

| Campo | Valor |
|---|---|
| Id | 009-recepcion-tecnico-pdf |
| Rama | `main` |
| Estado | En curso (06/11/2026) |
| Depende de | [007](../007-chequeo-consultas/spec.md) (lista de Chequeos, campo `recepcionado`), [008](../008-chequeo-formulario/spec.md) (formulario y `RecepcionDocumentoTecnico`) |
| Versión | 1 (06/11/2026) |

## Contexto

Al tocar una O/T en **Chequeo › Chequeos**, la app Android decide a qué pantalla ir según si la O/S
está recepcionada (código compartido por el usuario, 06/11/2026):

```java
if (DatRecepcion.equals("true")) {
    data.setTipoDocumento("RECEP");
    startActivity(new Intent(getApplicationContext(), RecepcionTecnico.class));  // con el PDF
} else {
    startActivity(new Intent(getApplicationContext(), Chequeo.class));           // directo al chequeo
}
```

Antes de esta spec la app siempre pasaba por la pantalla de recepción y el PDF era un recuadro de
muestra.

## Contrato (verificado en Desa, 06/11/2026)

Contrato: [`contracts/recepcion-tecnico-pdf.openapi.yaml`](contracts/recepcion-tecnico-pdf.openapi.yaml).

`GET /RutaDocumentoFirma?vehiculo&orden&tipo&subsidiaria` (Bearer) → URL del acta:

```json
{"results":[{"RUTA":"https://www.hunteronline.com.ec/IMGCOTIZADORWEB/GUIARECEPCION/Acta_Recepción_Vehículo_645107_OS_OS1025141923.pdf"}]}
```

| Parámetro | Valor | Origen |
|---|---|---|
| `vehiculo` | `idVehiculo` (645107) | Fila de ConsultaData |
| `orden` | OS **con prefijo** (`OS1025141923`) | Fila de ConsultaData |
| `tipo` | `RECEP` | Fijo (recepción) |
| `subsidiaria` | `2` | Sesión |

El servidor **arma la URL aunque el PDF no exista**: hay que descargarla y manejar el 404.

| OS | `recepcionado` (ConsultaData) | PDF |
|---|---|---|
| OS1025141924 | `true` | ✅ 329 KB |
| OS1025141923 | `true` | ✅ 329 KB |
| OS1025141883 | `false` | ❌ 404 |

## Historias de usuario

### HU-1 — A dónde va el técnico al tocar una O/T (P1)

1. **Recepcionada** (`recepcionado = true`) → pantalla **Recepción de Taller** con el PDF del acta,
   Con/Sin Novedad, comentario y *Grabar* (`RecepcionDocumentoTecnico`, spec 008).
2. **No recepcionada** → directo al **formulario de Chequeo** (sin pantalla de recepción).
3. Modo demo (sin API): sigue como antes (pasa por la recepción).

### HU-2 — Visor del acta (P1)

1. Al abrir la recepción se pide la ruta (`RutaDocumentoFirma`) y se descarga el PDF.
2. Se muestra dentro de la app, con desplazamiento y zoom.
3. Mientras carga: indicador. Si falla (ruta vacía, 404, sin red): mensaje claro y *Reintentar*.

## Requisitos funcionales

| Id | Requisito |
|---|---|
| FR-001 | La decisión recepción/chequeo usa `recepcionado` de ConsultaData. |
| FR-002 | `RutaDocumentoFirma` con `vehiculo` = idVehiculo, `orden` = OS con prefijo, `tipo` = RECEP. |
| FR-003 | El PDF se descarga de la URL devuelta (codificando tildes) y se ve dentro de la app. |
| FR-004 | Un 404 o error no bloquea: se puede seguir con Con/Sin Novedad y *Grabar*. |

## Preguntas abiertas

1. [NEEDS CLARIFICATION] Android también tiene los tipos `ENTRE` (acta de entrega) y `REVEH`: ¿se
   usan en esta pantalla o en otra?
2. [NEEDS CLARIFICATION] `RecepcionDocumentoTecnico` (*Grabar*) sigue respondiendo 500 (spec 008).

## Criterios de éxito

- SC-001: OS1025141923 (técnico con la O/T) → pantalla de recepción con el PDF visible.
- SC-002: OS1025141883 → directo al formulario de Chequeo.
- SC-003: `flutter test --exclude-tags live` en verde con las pruebas nuevas.
