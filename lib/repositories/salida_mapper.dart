import '../core/app_dates.dart';
import '../models/reception_models.dart';
import '../models/workshop_models.dart';
import 'json_campos.dart';

/// Salida de Vehículos: `GET /ConsultaRecepcionGeneral` (opción 8 lista, 9
/// contadores) y `GET /GenerarEntregaVehiculo`, como Android
/// `ConsultarRecepcionGeneral` y `GenerarRecepcionActaVehiculo`.
class SalidaMapper {
  SalidaMapper._();

  static const opcionLista = '8';
  static const opcionConteos = '9';

  /// `envio` de GenerarEntregaVehiculo: "N", porque el acta con la firma la
  /// genera después GenerarDocumentoPdf.
  static const envio = 'N';

  static Map<String, String> parametros({
    required String opcion,
    required String usuario,
    required String subsidiaria,
    DateTime? desde,
    DateTime? hasta,
  }) => {
    'opcion': opcion,
    'fechaini': AppDates.fmt(desde ?? AppDates.hoy),
    'fechafin': AppDates.fmt(hasta ?? desde ?? AppDates.hoy),
    'usuario': usuario,
    'subsidiaria': subsidiaria,
  };

  /// Etapa desde `TIPO` (lista) o `TIP` (contadores). Los códigos no sirven:
  /// en la lista Recepción es `CODTP` 1 y en los contadores `ORI` 5.
  /// Desconocida → Recepción.
  static OrderStage etapa(String tipo) {
    final t = tipo.toUpperCase();
    if (t.contains('SALIDA')) return OrderStage.salida;
    if (t.contains('APROB')) return OrderStage.aprobacion;
    if (t.contains('CONTROL') || t.contains('CALIDAD')) {
      return OrderStage.control;
    }
    if (t.contains('REVISION') || t.contains('REVISIÓN')) {
      return OrderStage.revision;
    }
    return OrderStage.recepcion;
  }

  /// Filas de `{"results": [{RECE, ORDE, ORDENET, ENTR, RECI, VEH, CLI, CLIE,
  /// VEHI, TALL, TIPO, CODTP, …}]}`.
  static List<SalidaRow> lista(dynamic data) {
    final results = campo(decodificarJson(data), 'results');
    if (results is! List) return const [];
    return [
      for (final r in results)
        if (r is Map) fila(r),
    ];
  }

  static SalidaRow fila(Map m) {
    final ordenNet = texto(m, 'ORDENET');
    final cedula = texto(m, 'CLI');
    // CLIE = "0918582289 - JUAN GOMEZ"; puede venir vacío.
    final clie = texto(m, 'CLIE');
    final i = clie.indexOf(' - ');
    final tipo = texto(m, 'TIPO');
    return SalidaRow(
      order: ServiceOrder(
        os: ordenNet.isEmpty ? '' : 'OS$ordenNet',
        producto: '',
        lugarFecha: '',
        fecha: AppDates.hoy,
        client: Client(
          name: i >= 0 ? clie.substring(i + 3).trim() : clie,
          ruc: cedula,
          direccion: '',
          telefono: '',
          email: '',
        ),
        vehicle: const Vehicle(
          placa: '',
          motor: '',
          chasis: '',
          marca: '',
          tipo: '',
          modelo: '',
          color: '',
          comentario: '',
          cv: '',
        ),
        idOrdenServicio: texto(m, 'ORDE'),
        idVehiculo: texto(m, 'VEH'),
        taller: texto(m, 'TALL'),
      ),
      taller: texto(m, 'TALL'),
      entregaCliente: texto(m, 'ENTR'),
      stage: etapa(tipo),
      tipo: tipo,
      vehiculo: texto(m, 'VEHI'),
    );
  }

  /// `{"results": [{CANT, TIP, ORI}]}`; "Total" va aparte.
  static SalidaConteos conteos(dynamic data) {
    final results = campo(decodificarJson(data), 'results');
    final porEtapa = {for (final s in OrderStage.values) s: 0};
    var total = 0;
    if (results is List) {
      for (final r in results) {
        if (r is! Map) continue;
        final cant = int.tryParse(texto(r, 'CANT')) ?? 0;
        final tip = texto(r, 'TIP');
        if (tip.toUpperCase() == 'TOTAL') {
          total = cant;
        } else {
          final s = etapa(tip);
          porEtapa[s] = porEtapa[s]! + cant;
        }
      }
    }
    return SalidaConteos(porEtapa: porEtapa, total: total);
  }

  /// Query de GenerarEntregaVehiculo para la fila [r]. `firma` va vacía: la
  /// firma va en el cuerpo de GenerarDocumentoPdf, no en esta URL.
  static Map<String, String> generar(
    SalidaRow r, {
    required String usuario,
    required String subsidiaria,
  }) => {
    'cliente': r.order.client.ruc, // cédula
    'usuario': usuario,
    'orden': r.order.osNumber, // 1025141923, sin "OS" (ORDENET)
    'vehiculo': r.order.idVehiculo,
    'firma': '',
    'envio': envio,
    'subsidiaria': subsidiaria,
  };
}
