# Plan técnico: 003-recepcion-accesorios

Basado en [spec.md](spec.md). Reutiliza todo lo de la spec 002 (`Repositories.apiTaller`, sesión global).

## Arquitectura

```
ConsultaRecepcion ──► RecepcionMapper ──► ServiceOrder.observacion
                                              └─► ReceptionForm.novedadComercial ──► TextFormField

ReceptionDetailScreen.initState ──► ReceptionForm.cargarAccesorios(Repositories.taller)
                                       └─► TallerRepository.fetchAccesorios(order)
                                             ├─ MockTallerRepository → accesorios de ejemplo
                                             └─ ApiTallerRepository  → ApiTaller.get('ConsultaAccesorio',
                                                    {usuario, orden, opcion: 20, subsidiaria})
                                                    └─► AccesoriosMapper (A1/A2 + A3/A4 → Accessory)
AccessoriesTab: cargando │ error + Reintentar │ vacío │ lista (solo descripción)
```

## Componentes

| Componente | Archivo | Requisitos |
|---|---|---|
| `ServiceOrder.observacion` | `lib/models/reception_models.dart` | FR-001 |
| `Accessory.codigo` | `lib/models/reception_models.dart` | FR-006 |
| `RecepcionMapper` (lee `observacion`) | `lib/repositories/recepcion_mapper.dart` | FR-001 |
| `AccesoriosMapper` | `lib/repositories/accesorios_mapper.dart` | HU-2.2–2.4 |
| `TallerRepository.fetchAccesorios` (+ mock y API) | `lib/repositories/*taller_repository.dart` | FR-004, FR-005 |
| `ReceptionForm` (novedad inicial, `cargarAccesorios`, estados) | `lib/state/reception_form.dart` | FR-002, FR-007 |
| Campo de texto *Novedad Comercial* | `lib/screens/reception/tabs/vehicle_data_tab.dart` | FR-003 |
| Estados de la pestaña | `lib/screens/reception/tabs/accessories_tab.dart` | FR-007 |
| Disparo de la carga | `lib/screens/reception/reception_detail_screen.dart` | HU-2.1 |

## Decisiones

- **La carga vive en `ReceptionForm`**, que ya es el estado de la recepción: la pestaña solo pinta los
  estados y el reintento es llamar otra vez a `cargarAccesorios`.
- **Se ordena por el número del código** (A1, A2 … A30) porque el API devuelve las filas ordenadas
  como texto (A1, A11, A13 … A3). Pregunta abierta 3.
- **`opcion=20` fijo** en `ApiTallerRepository` hasta confirmar su significado (pregunta 1).
- El catálogo `catalogoNovedadComercial` deja de usarse en la recepción; se conserva en `AppCatalogs`
  por si otra pantalla lo necesita.

## Verificación

| Nivel | Comando | Qué cubre |
|---|---|---|
| Unitarias | `flutter test --exclude-tags live` | Mapeo, parámetros, sesión, estados del formulario |
| Manual | Chrome (`--disable-web-security`) y celular | OS `1025141913`: novedad y accesorios |
