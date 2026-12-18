import '../models/reception_models.dart';
import 'json_campos.dart';

/// Convierte la respuesta de `GET /ConsultaRecepcion` en [ServiceOrder].
class RecepcionMapper {
  RecepcionMapper._();

  static const _meses = {
    'ENERO': 1,
    'FEBRERO': 2,
    'MARZO': 3,
    'ABRIL': 4,
    'MAYO': 5,
    'JUNIO': 6,
    'JULIO': 7,
    'AGOSTO': 8,
    'SEPTIEMBRE': 9,
    'SETIEMBRE': 9,
    'OCTUBRE': 10,
    'NOVIEMBRE': 11,
    'DICIEMBRE': 12,
  };

  /// Órdenes de `{"results": [...]}` (también si llega como string). Un
  /// formato inesperado se trata como "sin resultados".
  static List<ServiceOrder> lista(dynamic data) {
    final results = campo(decodificarJson(data), 'results');
    if (results is! List) return const [];
    return [
      for (final r in results)
        if (r is Map) orden(r),
    ];
  }

  static ServiceOrder orden(Map m) {
    final fechaTexto = texto(m, 'fecha');
    return ServiceOrder(
      os: texto(m, 'ordenservicio'),
      producto: texto(m, 'producto'),
      lugarFecha: texto(m, 'lugar'),
      fecha: fecha(fechaTexto) ?? _hoy(),
      client: Client(
        name: texto(m, 'cliente'),
        ruc: texto(m, 'identificacion'),
        direccion: texto(m, 'direccion'),
        telefono: texto(m, 'telefono'),
        email: texto(m, 'correo'),
      ),
      vehicle: Vehicle(
        placa: texto(m, 'placa'),
        motor: texto(m, 'motor'),
        chasis: texto(m, 'chasis'),
        marca: texto(m, 'marca'),
        tipo: tipo(texto(m, 'vehiculo')),
        modelo: texto(m, 'modelo'),
        color: texto(m, 'color'),
        comentario: texto(m, 'comentarioOS'),
        cv: texto(m, 'codigoVehiculo'), // supuesto, sin confirmar
      ),
      idOrdenServicio: texto(m, 'idOrdenServicio'),
      idOrdenTrabajo: texto(m, 'idOrdenTrabajo'),
      ordenTrabajo: texto(m, 'ordenTrabajo'),
      estadoOT: texto(m, 'estadoOT'),
      idCliente: texto(m, 'idCliente'),
      idVehiculo: texto(m, 'idVehiculo'),
      idTaller: texto(m, 'idTaller'),
      taller: texto(m, 'Taller'),
      tipoTrabajo: texto(m, 'tipoTrabajo'),
      item: texto(m, 'item'),
      anio: texto(m, 'anioVehiculo'),
      observacion: texto(m, 'observacion'),
      consideracion: texto(m, 'consideracion'),
      empresaId: texto(m, 'empresaid'),
      sucursalId: texto(m, 'sucursalid'),
      auditoria: texto(m, 'auditoria'),
    );
  }

  /// `"19 OCTUBRE 2026"` → `DateTime(2026, 10, 19)`; `null` si no se entiende.
  static DateTime? fecha(String s) {
    final p = s.trim().toUpperCase().split(RegExp(r'\s+'));
    if (p.length != 3) return null;
    final dia = int.tryParse(p[0]);
    final mes = _meses[p[1]];
    final anio = int.tryParse(p[2]);
    if (dia == null || mes == null || anio == null || dia < 1 || dia > 31) {
      return null;
    }
    return DateTime(anio, mes, dia);
  }

  /// Tipo dentro del resumen `vehiculo` ("… TIP.:SEDAN MOD.:…" → "SEDAN"):
  /// el API no lo envía por separado.
  static String tipo(String vehiculo) {
    final m = RegExp(
      r'TIP\.?:\s*(.*?)\s*(?=\s[A-Z]{3}\.?:|$)',
    ).firstMatch(vehiculo);
    return m?.group(1)?.trim() ?? '';
  }

  static DateTime _hoy() {
    final n = DateTime.now();
    return DateTime(n.year, n.month, n.day);
  }
}
