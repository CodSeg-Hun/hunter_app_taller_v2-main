import '../core/app_dates.dart';
import '../models/reception_models.dart';
import '../models/session_models.dart';
import '../models/workshop_models.dart';
import 'asignacion_mapper.dart';
import 'json_campos.dart';

/// Parámetros y respuestas de Chequeo: `GET /ConsultaData` (pestaña Chequeos),
/// `GET /ConsultatecnicoAsignar?opcion=2` (filtro Técnico) y
/// `GET /ConsultasGeneralesNetsuite?opcionWs=6` (catálogo de Novedades). La
/// pestaña Novedad usa `ConsultaSupervisor` igual que Asignación.
class ChequeoMapper {
  ChequeoMapper._();

  /// `opcion` de ConsultatecnicoAsignar: técnicos para filtrar.
  static const comboTecnicosFiltro = '2';

  /// `opcionWs` de ConsultasGeneralesNetsuite: catálogo de Novedades.
  static const opcionNovedades = '6';

  /// Código del API para "TODOS LOS TECNICOS" / sin OS.
  static const codigoTodos = '0';

  /// Query de ConsultaData. Como la app Android, la OS va solo con sus dígitos
  /// (el servidor también acepta "OS"+número); sin número, "0". Con [tecnico]
  /// "0" (TODOS) Desa devuelve vacío.
  static Map<String, String> parametros({
    required String usuario,
    required String subsidiaria,
    required String tecnico,
    String os = '',
    DateTime? desde,
    DateTime? hasta,
  }) {
    final numero = os.replaceAll(RegExp(r'[^0-9]'), '');
    return {
      'fechaini': AppDates.fmt(desde ?? AppDates.hoy),
      'fechafin': AppDates.fmt(hasta ?? desde ?? AppDates.hoy),
      'tecnico': tecnico,
      'ordenServicio': numero.isEmpty ? codigoTodos : numero,
      'usuario': usuario,
      'subsidiaria': subsidiaria,
    };
  }

  /// Filtro Técnico con "TODOS LOS TECNICOS" primero (el API lo envía al
  /// final).
  static List<Technician> tecnicos(dynamic data) {
    final todos = [
      for (final c in AsignacionMapper.combo(data))
        if (c.codigo.isNotEmpty)
          Technician(code: c.codigo, name: c.descripcion),
    ];
    return [
      ...todos.where((t) => t.code == codigoTodos),
      ...todos.where((t) => t.code != codigoTodos),
    ];
  }

  /// Técnico del filtro al abrir: el propio usuario si está en el combo; si
  /// no, el primero ("TODOS").
  static Technician tecnicoPorDefecto(List<Technician> combo, String propio) =>
      combo.firstWhere(
        (t) => propio.isNotEmpty && t.code == propio,
        orElse: () => combo.first,
      );

  /// El técnico (rol `T`) solo se ve a sí mismo: su código es `UsuarioNet` del
  /// login.
  static Technician propio(UserSession s) =>
      Technician(code: s.usuarioNet, name: s.nombre);

  /// O/Trabajo de `{"results": [...]}`: misma forma que ConsultaSupervisor.
  static List<WorkOrder> lista(dynamic data) => AsignacionMapper.lista(data);

  /// O/Servicio para las pantallas originales del chequeo (Recepción de
  /// Taller y formulario) cuando la O/T viene del API y no está en el
  /// directorio de ejemplo: cliente y vehículo salen de la fila.
  static ServiceOrder ordenDesdeOt(WorkOrder w) => ServiceOrder(
    os: w.os,
    producto: w.productos,
    lugarFecha: '',
    fecha: AppDates.hoy,
    client: Client(
      name: w.cliente,
      ruc: w.identificacion,
      direccion: '',
      telefono: '',
      email: '',
    ),
    vehicle: Vehicle(
      placa: datoVehiculo(w.vehiculo, 'PLC'),
      motor: datoVehiculo(w.vehiculo, 'MOT'),
      chasis: datoVehiculo(w.vehiculo, 'CHA'),
      marca: datoVehiculo(w.vehiculo, 'MAR'),
      tipo: datoVehiculo(w.vehiculo, 'TIP'),
      modelo: datoVehiculo(w.vehiculo, 'MOD'),
      color: datoVehiculo(w.vehiculo, 'COL'),
      comentario: '',
      cv: '',
    ),
    idOrdenServicio: w.idOrdenServicio,
    idOrdenTrabajo: w.idOrdenTrabajo,
    ordenTrabajo: w.ot,
    idCliente: w.idCliente,
    idVehiculo: w.idVehiculo,
    idTaller: w.idTaller,
    tipoTrabajo: w.tipoTrabajo,
  );

  /// Valor de una etiqueta del texto `vehiculo` del API
  /// ("PLC.:ABC-1234 MOT.:… MAR.:KIA TIP.:SEDAN COL."), hasta la siguiente.
  static String datoVehiculo(String texto, String etiqueta) {
    const sig = r'(?=\s+(?:PLC|MOT|CHA|MAR|TIP|MOD|COL)(?:\.?:|\.)|$)';
    final m = RegExp(
      '\\b$etiqueta(?:\\.?:|\\.)\\s*(.*?)\\s*$sig',
    ).firstMatch(texto);
    return m?.group(1)?.trim() ?? '';
  }

  /// Query de `GET /GrabaIncidencia` (Novedad › Grabar; escribe), como
  /// Android `Graba_incidencia`. `id2` lleva el texto de Observación, no la
  /// descripción de la novedad que envía Android.
  static Map<String, String> grabaIncidencia({
    required Novedad novedad,
    required String observacion,
    required WorkOrder w,
    required String usuarioNet,
    required String subsidiaria,
    required String latitud,
    required String longitud,
  }) => {
    'id1': novedad.codigo,
    'id2': observacion,
    'ordenServicio': w.idOrdenServicio, // id interno (3465123)
    'usuario': usuarioNet,
    'latitud': latitud,
    'longitud': longitud,
    'turnoId': '0',
    'subsidiaria': subsidiaria,
  };

  /// `origen` de las fotos del chequeo.
  static const origenFotos = 'CHE';

  /// Query de `GET /EnviarEmailFoto` (Imagen › Enviar fotos): envía un correo
  /// tras subir las fotos.
  static Map<String, String> emailFoto({
    required WorkOrder w,
    required String usuario,
    required String subsidiaria,
    required String latitud,
    required String longitud,
  }) => {
    'ordenServicio': w.idOrdenServicio,
    'usuario': usuario,
    'latitud': latitud,
    'longitud': longitud,
    'ordentrabajo': w.ot, // "OT0000172580"
    'subsidiaria': subsidiaria,
  };

  /// Catálogo de `{"results": [{codigo, descripcion}]}` en el orden del API.
  static List<Novedad> novedades(dynamic data) {
    final results = campo(decodificarJson(data), 'results');
    if (results is! List) return const [];
    return [
      for (final r in results)
        if (r is Map)
          Novedad(
            codigo: texto(r, 'codigo'),
            descripcion: texto(r, 'descripcion'),
          ),
    ];
  }
}
