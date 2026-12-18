import '../core/app_dates.dart';
import '../models/chequeo_detalle.dart';
import '../models/reception_models.dart';
import '../models/session_models.dart';
import '../models/workshop_models.dart';
import 'chequeo_mapper.dart';
import 'json_campos.dart';

/// Parámetros y respuestas del formulario de Chequeo:
/// `GET /ConsultaOrdenes` (opciones 1–5), `GET /ConsultarIncidencias`,
/// `GET /ConsultasGeneralesNetsuite?opcionWs=7` (estado del dispositivo) y
/// `GET /ConsultasGenerales?opcionWs=3` (estado de la orden).
class ChequeoFormMapper {
  ChequeoFormMapper._();

  /// `opcion` de ConsultaOrdenes.
  static const opcionOrden = '1';
  static const opcionTrabajos = '2';
  static const opcionServicios = '3';
  static const opcionDispositivos = '4';
  static const opcionDispositivo = '5';

  /// `opcionWs` de los catálogos.
  static const opcionEstadosDispositivo = '7'; // ConsultasGeneralesNetsuite
  static const opcionEstadosOrden = '3'; // ConsultasGenerales

  /// Mensaje con el que `ConsultarIncidencias` responde 400 cuando la orden
  /// no tiene incidencias: es una lista vacía, no un error.
  static const sinDatos = 'No se existen datos';

  /// Query de ConsultaOrdenes. [orden] es el `idOrdenServicio` (con el número
  /// de OS el servidor tarda más de 30 s).
  static Map<String, String> parametros({
    required String orden,
    required String opcion,
    required String subsidiaria,
    String dispositivo = '',
  }) => {
    'ordenServicio': orden,
    'opcion': opcion,
    'dispositivo': dispositivo,
    'subsidiaria': subsidiaria,
  };

  static List<Map> _filas(dynamic data) {
    final d = decodificarJson(data);
    final lista = d is List ? d : campo(d, 'results') ?? campo(d, 'respuesta');
    if (lista is! List) return const [];
    return [
      for (final r in lista)
        if (r is Map) r,
    ];
  }

  /// Opción 1 → O/Servicio con vehículo y cliente. Sin filas, la de [w].
  static ServiceOrder orden(dynamic data, WorkOrder w) {
    final f = _filas(data);
    if (f.isEmpty) return ChequeoMapper.ordenDesdeOt(w);
    final m = f.first;
    return ServiceOrder(
      os: texto(m, 'ordenservicio').isEmpty ? w.os : texto(m, 'ordenservicio'),
      producto: w.productos,
      lugarFecha: texto(m, 'ubicacion'),
      fecha: AppDates.hoy,
      client: Client(
        name: texto(m, 'cliente'),
        ruc: texto(m, 'identificacion'),
        direccion: texto(m, 'direccion'),
        telefono: texto(m, 'telefono'),
        email: '',
      ),
      vehicle: Vehicle(
        placa: texto(m, 'placa'),
        motor: texto(m, 'motor'),
        chasis: texto(m, 'chasis'),
        marca: texto(m, 'marca'),
        tipo: ChequeoMapper.datoVehiculo(texto(m, 'vehiculo'), 'TIP'),
        modelo: texto(m, 'modelo'),
        color: texto(m, 'color'),
        comentario: texto(m, 'comentario'),
        cv: '',
      ),
      idOrdenServicio: texto(m, 'idordenservicio'),
      idOrdenTrabajo: w.idOrdenTrabajo,
      ordenTrabajo: w.ot,
      idCliente: texto(m, 'idcliente'),
      idVehiculo: texto(m, 'idvehiculo'),
      idTaller: w.idTaller,
      tipoTrabajo: w.tipoTrabajo,
      anio: texto(m, 'anio'),
    );
  }

  /// Opción 2 → la fila de la O/Trabajo [ot] (`null` si no está).
  static TrabajoOrden? trabajo(dynamic data, String ot) =>
      trabajos(data).where((t) => t.ot == ot).firstOrNull;

  /// Opción 2 → todas las O/Trabajo de la orden.
  static List<TrabajoOrden> trabajos(dynamic data) => [
    for (final m in _filas(data))
      TrabajoOrden(
        ot: texto(m, 'ordentrabajo'),
        estado: texto(m, 'estadoOT'),
        producto: texto(m, 'producto'),
        grupo: texto(m, 'grupo'),
        dispositivo: texto(m, 'dispositivo'),
        tipoDispositivo: texto(m, 'tipodispositivo'),
        fechaTrabajo: texto(m, 'fechatrabajo'),
        horaTrabajo: texto(m, 'horatrabajo'),
        novedades: texto(m, 'novedades'),
        observaciones: texto(m, 'observaciones'),
      ),
  ];

  /// Opción 2 → `accion`/`entregaDirecta` de cada fila (regla del Estado
  /// del dispositivo).
  static List<AccionTrabajo> acciones(dynamic data) => [
    for (final m in _filas(data))
      AccionTrabajo(
        accion: texto(m, 'accion'),
        entregaDirecta: texto(m, 'entregadirecta').toUpperCase() == 'S',
      ),
  ];

  /// Opción 3 → servicios para marcar Sí/No.
  static List<ServiceItem> servicios(dynamic data) => [
    for (final m in _filas(data))
      if (texto(m, 'nombreservicio').isNotEmpty)
        ServiceItem(texto(m, 'nombreservicio')),
  ];

  /// Tipo del dispositivo por el prefijo de su descripción ("MON -
  /// 4634238459"), como Android: LOJ 001, MON 002, SIM 003, otro 000.
  static String tipoPorPrefijo(String descripcion) =>
      switch (descripcion.trim().toUpperCase()) {
        final d when d.startsWith('LOJ') => '001',
        final d when d.startsWith('MON') => '002',
        final d when d.startsWith('SIM') => '003',
        _ => '000',
      };

  /// Opción 4 → dispositivos de la orden, sin "NINGUN" (código 0).
  static List<ItemCombo> dispositivos(dynamic data) => [
    for (final c in combo(data))
      if (c.codigo.isNotEmpty && c.codigo != ChequeoMapper.codigoTodos) c,
  ];

  /// Opción 5 → datos del dispositivo (`null` sin filas). [descripcion] es la
  /// del combo de la opción 4 ("MON - HUNTERJORGERF1").
  static DeviceInfo? dispositivo(dynamic data, String descripcion) {
    final f = _filas(data);
    if (f.isEmpty) return null;
    final m = f.first;
    return DeviceInfo(
      dispositivo: descripcion.isEmpty ? texto(m, 'serie') : descripcion,
      serie: texto(m, 'serie'),
      unidad: texto(m, 'unidad'),
      modelo: texto(m, 'modelo'),
      vid: texto(m, 'vid'),
      ip: texto(m, 'ip'),
      simCard: texto(m, 'simcard'),
      ubicacion: texto(m, 'ubicacion'),
      servidor: texto(m, 'servidor'),
      firmware: texto(m, 'firmware'),
      script: texto(m, 'script'),
      apn: texto(m, 'apn'),
      tipo: texto(m, 'tipo'),
      activacion: texto(m, 'activacion'),
      respuesta: texto(m, 'respuesta'),
    );
  }

  /// Combo `{codigo, descripcion}` de `results` o `respuesta` (el código
  /// puede venir como número).
  static List<ItemCombo> combo(dynamic data) => [
    for (final m in _filas(data))
      ItemCombo(
        codigo: texto(m, 'codigo'),
        descripcion: texto(m, 'descripcion'),
      ),
  ];

  /// Catálogo de estados con su código (lo que espera Grabatrabajos), en el
  /// orden del API.
  static List<ItemCombo> estados(dynamic data) => [
    for (final c in combo(data))
      if (c.codigo.isNotEmpty && c.descripcion.isNotEmpty) c,
  ];

  /// `usuario` de RecepcionDocumentoTecnico: el técnico asignado a la O/T
  /// (`idtecnico` de ConsultaData); si no tiene, el `UsuarioNet` del login.
  /// Nunca el usuarioId: Netsuite lo rechaza como "valor de campo no válido
  /// para custrecord_ht_ot_tecnicoasignacion". Grabatrabajos no lo usa: ahí
  /// va solo el asignado.
  static String tecnicoNetsuite(WorkOrder w, UserSession? s) =>
      w.tecnico.code.isNotEmpty ? w.tecnico.code : s?.usuarioNet ?? '';

  /// Código de Netsuite del supervisor: el `UsuarioNet` de quien graba si es
  /// supervisor (`S` / `V`); un técnico no tiene supervisor en la sesión.
  static String supervisorNetsuite(UserSession? s) =>
      s != null && s.esSupervisor ? s.usuarioNet : '';

  /// Cuerpo de `POST /Grabatrabajos` (`GuardarTrabajoDTO`), en el orden de
  /// `ws.Graba_trabajos(...)` de Android. Van vacíos a propósito los campos
  /// de origen aún desconocido: `servicio`, `servcomentario`, `sensors` y los
  /// de fotos (`orden`, `archivobit`, `origen`, `secuencial`).
  static Map<String, String> grabaTrabajos({
    required String usuario,
    required String supervisor,
    required String tecnico,
    required String ubicacion,
    required String subsidiaria,
    required String idOrdenServicio,
    required String idOrdenTrabajo,
    required String ordenTrabajo,
    required String serie,
    required String estadoDispositivo,
    required String estadoTrabajo,
    required String comentario,
    required String latitud,
    required String longitud,
  }) => {
    'idsupervisor': supervisor, // código de Netsuite ([supervisorNetsuite])
    'idtecnico': tecnico, // código de Netsuite del asignado; vacío si no hay
    'ubicacion': ubicacion, // Ubicación del dispositivo (opción 5)
    'estadodispositivo': estadoDispositivo, // codigoestadodisp
    'comentario': comentario, // str_comentario
    'idordentrabajo': idOrdenTrabajo, // str_trabajo
    'serie': serie, // str_dispositivo
    'estadotrabajo': estadoTrabajo, // str_estado
    'ordenservicio': idOrdenServicio, // str_servicio (por posición)
    'latitud': latitud,
    'longitud': longitud,
    'ordentrabajo': ordenTrabajo, // str_ordentrabajo
    'servicio': '',
    'servcomentario': '',
    'sensors': '',
    'subsidiaria': subsidiaria,
    'orden': '',
    'usuario': usuario,
    'archivobit': '',
    'origen': '',
    'secuencial': '',
  };

  /// Cuerpo de `POST /RecepcionDocumentoTecnico`: observación del técnico en
  /// la pantalla del acta, como Android `ConsultarRecepcionTecnico`. No se
  /// envía el DTO completo: con sus 41 campos (34 vacíos) el servidor
  /// responde 500.
  static Map<String, String> recepcionTecnico({
    required String usuario,
    required String subsidiaria,
    required WorkOrder w,
    required String comentario,
  }) => {
    'usuario': usuario,
    'clienteNet': w.idCliente, // id de Netsuite
    'ordenNet': w.idOrdenServicio, // id de Netsuite
    'opcion': opcionRecepcionTecnico,
    'cliente': w.identificacion, // cédula del cliente
    'taller': w.idTaller,
    'comentario': comentario,
    'subsidiaria': subsidiaria,
    'vehiculo': w.idVehiculo, // 1046750
    'orden': w.os, // con prefijo: "OS1025141924"
  };

  /// `opcion` de RecepcionDocumentoTecnico.
  static const opcionRecepcionTecnico = '7';

  /// `ConsultarIncidencias`: una línea por incidencia. El Swagger no documenta
  /// los campos (`IncidenciaResp` sin propiedades): se unen los valores de
  /// texto de cada fila.
  static List<String> incidencias(dynamic data) {
    final d = decodificarJson(data);
    final lista = d is List
        ? d
        : campo(d, 'results') ?? campo(d, 'respuesta') ?? campo(d, 'result');
    if (lista is! List) return const [];
    return [
      for (final r in lista)
        if (r is Map)
          r.values
              .map((v) => '${v ?? ''}'.trim())
              .where((v) => v.isNotEmpty)
              .join(' · ')
        else if ('${r ?? ''}'.trim().isNotEmpty)
          '$r'.trim(),
    ].where((s) => s.isNotEmpty).toList();
  }

  /// `ConsultarIncidencias` respondió 200 con `{}`: la orden sí tiene
  /// incidencias (sin ellas es 400 "No se existen datos"), pero como
  /// `IncidenciaResp` no tiene propiedades el servidor no envía el detalle.
  static bool incidenciasSinDetalle(dynamic data) {
    final d = decodificarJson(data);
    return d is Map && d.isEmpty;
  }
}
