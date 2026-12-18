import 'reception_models.dart';
import 'workshop_models.dart';

/// O/Trabajo tal como la devuelve `ConsultaOrdenes` opción 2.
class TrabajoOrden {
  final String ot; // OT0000172421
  final String estado; // O - PROCESANDO
  final String producto; // VENT HUNTER RASTREO LITE EQUIPO
  final String grupo; // MON - MONITOREO
  final String dispositivo; // HUNTERJORGERF1 (código para la opción 5)
  final String tipoDispositivo; // 001
  final String fechaTrabajo; // 04/09/2026
  final String horaTrabajo; // 9:28
  final String novedades;
  final String observaciones;

  const TrabajoOrden({
    required this.ot,
    this.estado = '',
    this.producto = '',
    this.grupo = '',
    this.dispositivo = '',
    this.tipoDispositivo = '',
    this.fechaTrabajo = '',
    this.horaTrabajo = '',
    this.novedades = '',
    this.observaciones = '',
  });
}

/// `accion` y `entregaDirecta` de cada fila de `ConsultaOrdenes` opción 2
/// (Android `listado_trabajos`).
class AccionTrabajo {
  final String accion; // 001
  final bool entregaDirecta;

  const AccionTrabajo({required this.accion, this.entregaDirecta = false});
}

/// Cómo se muestra la pestaña Dispositivo según `poblar_datos_dispositivo`
/// de Android: combo Estado visible/editable y Vid/Ip editables.
class ReglaDispositivo {
  final bool estadoVisible;
  final bool estadoEditable;
  final bool vidIpEditables;

  const ReglaDispositivo({
    this.estadoVisible = false,
    this.estadoEditable = false,
    this.vidIpEditables = false,
  });

  /// La primera acción conocida decide (Android corta el `for` ahí); sin
  /// ninguna, el Estado queda oculto. "011" solo existe para el tipo 002.
  factory ReglaDispositivo.de(List<AccionTrabajo> trabajos, String tipo) {
    for (final t in trabajos) {
      switch (t.accion) {
        case '001':
          return const ReglaDispositivo(estadoVisible: true);
        case '002':
          return ReglaDispositivo(
              estadoVisible: true, estadoEditable: t.entregaDirecta);
        case '003':
        case '006':
          return const ReglaDispositivo(
              estadoVisible: true, estadoEditable: true);
        case '011' when tipo == '002':
          return const ReglaDispositivo(
              estadoVisible: true, vidIpEditables: true);
      }
    }
    return const ReglaDispositivo();
  }
}

/// Ítem de un combo del API (dispositivos de la orden, estados).
class ItemCombo {
  final String codigo;
  final String descripcion;

  const ItemCombo({required this.codigo, required this.descripcion});
}

/// Todo lo que el formulario de Chequeo carga al abrir una O/Trabajo: orden,
/// O/T, servicios, dispositivos y catálogos.
class DetalleChequeo {
  /// `ConsultaOrdenes` opción 1: vehículo y cliente.
  final ServiceOrder orden;

  /// `ConsultaOrdenes` opción 2: la fila de esta O/Trabajo (`null` si el API
  /// no la devuelve).
  final TrabajoOrden? trabajo;

  /// `ConsultaOrdenes` opción 2: todas las O/Trabajo de la orden.
  final List<TrabajoOrden> trabajos;

  /// `ConsultaOrdenes` opción 3.
  final List<ServiceItem> servicios;

  /// `ConsultaOrdenes` opción 4, sin "NINGUN".
  final List<ItemCombo> dispositivos;

  /// `ConsultaOrdenes` opción 5 del dispositivo de la O/T (`null` si no
  /// tiene).
  final DeviceInfo? dispositivo;

  /// `ConsultasGeneralesNetsuite` opción 7, con código (`1` = 001 -
  /// INSTALADO): Grabatrabajos espera el código.
  final List<ItemCombo> estadosDispositivo;

  /// `ConsultasGenerales` opción 3, con código (`S` = ASIGNADO).
  final List<ItemCombo> estadosOrden;

  /// `ConsultarIncidencias`: historial, una línea por incidencia.
  final List<String> incidencias;

  /// `ConsultarIncidencias` respondió `{}`: hay incidencias, pero el servidor
  /// no envía el detalle.
  final bool incidenciasSinDetalle;

  /// `ConsultaOrdenes` opción 2: `accion` de todas las filas, en orden.
  final List<AccionTrabajo> acciones;

  const DetalleChequeo({
    required this.orden,
    this.trabajo,
    this.trabajos = const [],
    this.servicios = const [],
    this.dispositivos = const [],
    this.dispositivo,
    this.estadosDispositivo = const [],
    this.estadosOrden = const [],
    this.incidencias = const [],
    this.incidenciasSinDetalle = false,
    this.acciones = const [],
  });
}
