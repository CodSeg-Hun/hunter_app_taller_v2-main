import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../core/app_config.dart';
import '../models/chequeo_detalle.dart';
import '../models/control_calidad.dart';
import '../models/reception_models.dart';
import '../models/session_models.dart';
import '../models/workshop_models.dart';
import 'api_client.dart';
import 'accesorios_mapper.dart';
import 'api_taller.dart';
import 'asignacion_mapper.dart';
import 'chequeo_form_mapper.dart';
import 'chequeo_mapper.dart';
import 'control_calidad_mapper.dart';
import 'documento_pdf.dart';
import 'json_campos.dart';
import 'mock_taller_repository.dart';
import 'recepcion_mapper.dart';
import 'salida_mapper.dart';
import 'taller_repository.dart';

/// [TallerRepository] contra ApiTaller; lo que el API aún no cubre sale de
/// [datosEjemplo].
class ApiTallerRepository implements TallerRepository {
  ApiTallerRepository({
    required this.api,
    required this.sesion,
    this.datosEjemplo = const MockTallerRepository(),
  });

  final ApiTaller api;

  /// Sesión global (`Repositories.session`): de aquí salen `usuario` y
  /// `subsidiaria` de cada petición.
  final UserSession? Function() sesion;

  final TallerRepository datosEjemplo;

  @override
  bool get recepcionRequiereCriterio => true;

  @override
  Future<List<ServiceOrder>> searchOrders({
    String placa = '',
    String identificacion = '',
    String os = '',
  }) async {
    final p = placa.trim().toUpperCase();
    final id = identificacion.trim();
    final orden = os.replaceAll(RegExp(r'[^0-9]'), '');
    if (p.isEmpty && id.isEmpty && orden.isEmpty) return const [];

    final s = _sesionActiva();
    final data = await api.get('ConsultaRecepcion', {
      'usuario': s.usuarioId,
      if (id.isNotEmpty) 'identificacion': id,
      if (p.isNotEmpty) 'placa': p,
      if (orden.isNotEmpty) 'orden': orden,
      'subsidiaria': s.subsidiaria.codigo,
    }, timeout: timeoutConsulta);
    return RecepcionMapper.lista(data);
  }

  /// El significado de `opcion` = 20 aún no está confirmado.
  @override
  Future<List<Accessory>> fetchAccesorios(ServiceOrder order) async {
    final s = _sesionActiva();
    final data = await api.get('ConsultaAccesorio', {
      'usuario': s.usuarioId,
      'orden': order.osNumber,
      'opcion': '20',
      'subsidiaria': s.subsidiaria.codigo,
    }, timeout: timeoutConsulta);
    return AccesoriosMapper.lista(data);
  }

  /// La respuesta solo está declarada como string: se muestra su texto o su
  /// `mensaje`.
  @override
  Future<String> guardarRecepcion(Map<String, String> dto) async {
    _sesionActiva();
    final r = await api.post(
      'GuardaRecepcionNuevo',
      dto,
      timeout: timeoutGuardado,
    );
    final mensaje = r is String ? r.trim() : texto(r, 'mensaje');
    return mensaje.isEmpty ? 'Recepción registrada.' : mensaje;
  }

  /// Una imagen en base64 por datos móviles puede tardar más que los 15 s por
  /// defecto.
  static const timeoutFoto = Duration(seconds: 60);

  /// Con las fotos ya en el servidor, el backend genera el PDF y el correo:
  /// puede tardar más de 15 s.
  static const timeoutGuardado = Duration(seconds: 90);

  /// Una llamada por foto. El servidor responde `[{cODIGO, mENSAJE}]`
  /// serializado como texto; éxito = `cODIGO` "1".
  @override
  Future<void> enviarFoto({
    required String orden,
    required String usuario,
    required String subsidiaria,
    required int secuencial,
    required String base64,
    String comentario = '',
  }) async {
    final r = await api.post('ImagentoServerRecepcion', {
      'orden': orden,
      'usuario': usuario,
      'archivobit': base64,
      'origen': 'REC',
      'secuencial': '$secuencial',
      'subsidiaria': subsidiaria,
      // Campo opcional del GuardarTrabajoDTO.
      if (comentario.isNotEmpty) 'comentario': comentario,
    }, timeout: timeoutFoto);
    _validarFoto(r);
  }

  /// Cuerpo `FotoDTO`, como Android `setImagenUsuario(orden, usuario, base64,
  /// "CHE")`.
  @override
  Future<void> enviarFotoChequeo({
    required String orden,
    required String usuario,
    required String subsidiaria,
    required String base64,
  }) async {
    final r = await api.post('ImagentoServer', {
      'orden': orden,
      'usuario': usuario,
      'archivobit': base64,
      'origen': ChequeoMapper.origenFotos,
      'subsidiaria': subsidiaria,
    }, timeout: timeoutFoto);
    _validarFoto(r);
  }

  /// Validación estricta: solo `cODIGO` = "1" confirma que la foto se subió;
  /// cualquier otra respuesta es un fallo.
  static void _validarFoto(dynamic r) {
    final fila = r is List && r.isNotEmpty ? r.first : r;
    final codigo = texto(fila, 'codigo');
    if (codigo != '1') {
      final mensaje = texto(fila, 'mensaje');
      throw ApiException(
        mensaje.isNotEmpty
            ? mensaje
            : codigo.isEmpty
            ? 'El servidor no confirmó la foto.'
            : 'El servidor no guardó la foto.',
      );
    }
  }

  @override
  Future<List<Taller>> fetchTalleresAsignacion() async =>
      AsignacionMapper.talleres(
        await _comboAsignar(AsignacionMapper.comboTalleres),
      );

  /// Técnicos del supervisor de la sesión.
  @override
  Future<List<Technician>> fetchTecnicosAsignar() async =>
      AsignacionMapper.tecnicos(
        await _comboAsignar(AsignacionMapper.comboTecnicos),
      );

  Future<dynamic> _comboAsignar(String opcion) {
    final s = _sesionActiva();
    return api.get('ConsultatecnicoAsignar', {
      'opcion': opcion,
      'usuario': s.usuarioId,
      'subsidiaria': s.subsidiaria.codigo,
    }, timeout: timeoutConsulta);
  }

  @override
  Future<List<WorkOrder>> fetchAsignacion({
    String os = '',
    String taller = '',
    bool soloRecepcionada = false,
    DateTime? desde,
    DateTime? hasta,
  }) async {
    final s = _sesionActiva();
    final data = await api.get(
      'ConsultaSupervisor',
      AsignacionMapper.parametros(
        usuario: s.usuarioId,
        subsidiaria: s.subsidiaria.codigo,
        os: os,
        taller: taller,
        soloRecepcionada: soloRecepcionada,
        desde: desde,
        hasta: hasta,
      ),
      timeout: timeoutConsulta,
    );
    return AsignacionMapper.lista(data);
  }

  /// Una llamada por O/Trabajo. Responde `[{CODIGO, MENSAJE, HORA, TURNO}]`;
  /// con HTTP 200 la asignación queda guardada aunque `CODIGO` no sea "1"
  /// (p. ej. CODIGO 3 "TURNO YA FUE ASIGNADO AL TECNICO"), así que se devuelve
  /// "CODIGO n: MENSAJE" para mostrarlo, sin tratarlo como error.
  @override
  Future<String> guardarAsignacion(
    WorkOrder w, {
    required Technician tecnico,
    required bool fueraTaller,
    required bool fueraCiudad,
  }) async {
    final s = _sesionActiva();
    final r = await api.post(
      'GuardartecnicoAsignadoSysHunter',
      AsignacionMapper.guardar(
        w,
        tecnico: tecnico,
        fueraTaller: fueraTaller,
        fueraCiudad: fueraCiudad,
        // Como Android: el UsuarioNet, no el usuarioId que usan las consultas.
        usuario: s.usuarioNet,
        subsidiaria: s.subsidiaria.codigo,
      ),
      timeout: timeoutAsignacion,
    );
    final fila = r is List && r.isNotEmpty ? r.first : r;
    final codigo = texto(fila, 'codigo');
    final mensaje = fila is String ? fila.trim() : texto(fila, 'mensaje');
    if (codigo.isNotEmpty) return 'CODIGO $codigo: $mensaje';
    return mensaje.isEmpty ? 'Asignación guardada.' : mensaje;
  }

  @override
  Future<List<Technician>> fetchTecnicosChequeo() async =>
      ChequeoMapper.tecnicos(
        await _comboAsignar(ChequeoMapper.comboTecnicosFiltro),
      );

  @override
  Future<List<WorkOrder>> fetchChequeos({
    required String tecnico,
    String os = '',
    DateTime? desde,
    DateTime? hasta,
  }) async {
    final s = _sesionActiva();
    // Vacío no es "todos" ("0"): un técnico sin `UsuarioNet` no debe ver las
    // O/T de los demás.
    if (tecnico.isEmpty) {
      throw const ApiException(
        'Tu usuario no tiene código de técnico. Avisa a Sistemas.',
      );
    }
    final data = await api.get(
      'ConsultaData',
      ChequeoMapper.parametros(
        usuario: s.usuarioId,
        subsidiaria: s.subsidiaria.codigo,
        tecnico: tecnico,
        os: os,
        desde: desde,
        hasta: hasta,
      ),
      timeout: timeoutConsulta,
    );
    return ChequeoMapper.lista(data);
  }

  @override
  Future<List<Novedad>> fetchNovedadesChequeo() async {
    final s = _sesionActiva();
    final data = await api.get('ConsultasGeneralesNetsuite', {
      'opcionWs': ChequeoMapper.opcionNovedades,
      'subsidiaria': s.subsidiaria.codigo,
    }, timeout: timeoutConsulta);
    return ChequeoMapper.novedades(data);
  }

  /// Timeout de las consultas (GET de lectura): en producción
  /// ConsultaSupervisor sin "O/S Recepcionada" tarda 19–21 s.
  static const timeoutConsulta = Duration(seconds: 90);

  /// Timeout de las escrituras: por datos móviles pueden pasar de 15 s.
  static const timeoutEscritura = Duration(seconds: 45);

  static const timeoutAsignacion = Duration(minutes: 3);

  /// Todas las consultas en paralelo; el dispositivo (opción 5) se pide
  /// después, con el de la O/T (opción 2) o, si no tiene, el primero de la
  /// orden (opción 4).
  @override
  Future<DetalleChequeo> fetchDetalleChequeo(WorkOrder w) async {
    final s = _sesionActiva();
    final sub = s.subsidiaria.codigo;
    if (w.idOrdenServicio.isEmpty) {
      throw const ApiException('La O/Trabajo no tiene el id de su orden.');
    }
    final r = await Future.wait<dynamic>([
      _ordenes(w, ChequeoFormMapper.opcionOrden),
      _ordenes(w, ChequeoFormMapper.opcionTrabajos),
      _ordenes(w, ChequeoFormMapper.opcionServicios),
      _ordenes(w, ChequeoFormMapper.opcionDispositivos),
      api.get('ConsultasGeneralesNetsuite', {
        'opcionWs': ChequeoFormMapper.opcionEstadosDispositivo,
        'subsidiaria': sub,
      }, timeout: timeoutConsulta),
      api.get('ConsultasGenerales', {
        'usuario': s.usuarioId,
        'opcionWs': ChequeoFormMapper.opcionEstadosOrden,
        'incidencia': '0',
        'dispositivo': '',
        'tipoDispositivo': '',
        'subsidiaria': sub,
      }, timeout: timeoutConsulta),
      _incidencias(w.idOrdenServicio, sub),
    ]);
    final trabajo = ChequeoFormMapper.trabajo(r[1], w.ot);
    final dispositivos = ChequeoFormMapper.dispositivos(r[3]);
    final propio =
        dispositivos
            .where((d) => d.codigo == trabajo?.dispositivo)
            .firstOrNull ??
        dispositivos.firstOrNull;
    return DetalleChequeo(
      orden: ChequeoFormMapper.orden(r[0], w),
      trabajo: trabajo,
      trabajos: ChequeoFormMapper.trabajos(r[1]),
      servicios: ChequeoFormMapper.servicios(r[2]),
      dispositivos: dispositivos,
      dispositivo: propio == null
          ? null
          : await fetchDispositivoChequeo(w, propio),
      estadosDispositivo: ChequeoFormMapper.estados(r[4]),
      estadosOrden: ChequeoFormMapper.estados(r[5]),
      incidencias: ChequeoFormMapper.incidencias(r[6]),
      incidenciasSinDetalle: ChequeoFormMapper.incidenciasSinDetalle(r[6]),
      acciones: ChequeoFormMapper.acciones(r[1]),
    );
  }

  @override
  Future<DeviceInfo?> fetchDispositivoChequeo(WorkOrder w, ItemCombo d) async {
    final data = await _ordenes(
      w,
      ChequeoFormMapper.opcionDispositivo,
      dispositivo: d.codigo,
    );
    return ChequeoFormMapper.dispositivo(data, d.descripcion);
  }

  /// Grabatrabajos espera a que Netsuite procese la O/T: con 45 s se corta
  /// antes de la respuesta.
  static const timeoutChequeo = Duration(minutes: 4);

  @override
  Future<String> guardarChequeo(Map<String, String> dto) async {
    final texto = await _postTexto(
      'Grabatrabajos',
      dto,
      timeout: timeoutChequeo,
    );
    // Responde HTTP 200 aun cuando falla: {"results": {"results": [{"id": 0,
    // "mensaje": "Error al procesar la orden de trabajo-…"}]}}.
    _lanzarSiError(texto);
    return texto;
  }

  /// `tipo` de RutaDocumentoFirma: el mismo de GenerarDocumentoPdf.
  static const tipoActaRecepcion = DocumentoPdf.recepcion;
  static const tipoActaEntrega = DocumentoPdf.entrega;

  @override
  Future<String> fetchRutaActa(WorkOrder w) => _rutaDocumento(
    tipoActaRecepcion,
    orden: w.os,
    vehiculo: w.idVehiculo,
  );

  @override
  Future<String> fetchRutaActaEntrega(SalidaRow r) => _rutaDocumento(
    tipoActaEntrega,
    orden: r.order.osNumber,
    vehiculo: r.order.idVehiculo,
  );

  @override
  Future<String> fetchRutaActaRecepcionMostrador(ServiceOrder order) =>
      _rutaDocumento(
        tipoActaRecepcion,
        orden: order.os,
        vehiculo: order.idVehiculo,
      );

  /// El servidor arma el nombre del PDF con "OS_" + la `orden` que recibió
  /// quien lo generó, así que aquí va igual: el acta de recepción la genera
  /// GenerarDocumentoPdf con "OS" (`…_OS_OS1025141935.pdf`) y la de entrega
  /// GenerarEntregaVehiculo sin "OS" (`…_OS_1025141936.pdf`). `vehiculo` es
  /// el código del vehículo.
  Future<String> _rutaDocumento(
    String tipo, {
    required String orden,
    required String vehiculo,
  }) async {
    final s = _sesionActiva();
    final data = await api.get('RutaDocumentoFirma', {
      'vehiculo': vehiculo,
      'orden': orden,
      'tipo': tipo,
      'subsidiaria': s.subsidiaria.codigo,
    }, timeout: timeoutConsulta);
    final filas = campo(decodificarJson(data), 'results');
    if (filas is! List || filas.isEmpty) return '';
    return texto(filas.first, 'RUTA');
  }

  @override
  Future<String> grabarIncidencia(Map<String, String> query) =>
      _getTexto('GrabaIncidencia', query);

  @override
  Future<String> enviarEmailFoto(Map<String, String> query) =>
      _getTexto('EnviarEmailFoto', query);

  /// GET que escribe (GrabaIncidencia, EnviarEmailFoto): devuelve la
  /// respuesta como texto y trata `"mensaje": "Error …"` como error.
  Future<String> _getTexto(String metodo, Map<String, String> query) async {
    _sesionActiva();
    final r = await api.get(metodo, query, timeout: timeoutEscritura);
    final texto = r == null ? '' : (r is String ? r : jsonEncode(r));
    _lanzarSiError(texto);
    return texto;
  }

  @override
  Future<String> guardarRecepcionTecnico(Map<String, String> dto) =>
      _postTexto('RecepcionDocumentoTecnico', dto);

  /// Algunos métodos (p. ej. Grabatrabajos) responden HTTP 200 aun cuando
  /// fallan, con `"mensaje": "Error …"` en el cuerpo: eso se trata como error
  /// para no darlo por guardado.
  static void _lanzarSiError(String texto) {
    final error = RegExp(r'"mensaje"\s*:\s*"(Error[^"]*)"').firstMatch(texto);
    if (error != null) {
      throw ApiException(error.group(1)!, statusCode: 200, cuerpo: texto);
    }
  }

  /// POST que devuelve la respuesta tal cual como texto (el Swagger la
  /// declara `string` sin formato): se muestra al usuario para ver qué falta.
  Future<String> _postTexto(
    String metodo,
    Map<String, String> dto, {
    Duration timeout = timeoutEscritura,
  }) async {
    _sesionActiva();
    final r = await api.post(metodo, dto, timeout: timeout);
    if (r == null) return '';
    return r is String ? r : jsonEncode(r);
  }

  Future<dynamic> _ordenes(
    WorkOrder w,
    String opcion, {
    String dispositivo = '',
  }) => api.get(
    'ConsultaOrdenes',
    ChequeoFormMapper.parametros(
      orden: w.idOrdenServicio,
      opcion: opcion,
      dispositivo: dispositivo,
      subsidiaria: _sesionActiva().subsidiaria.codigo,
    ),
    timeout: timeoutConsulta,
  );

  /// `GET /ConsultarIncidencias`: el servidor responde 400 "No se existen
  /// datos" cuando la orden no tiene incidencias; eso es `null` (lista vacía).
  /// Devuelve la respuesta cruda: el mapper la lee como historial y como
  /// "sin detalle" (`{}`).
  Future<dynamic> _incidencias(String orden, String subsidiaria) async {
    try {
      return await api.get('ConsultarIncidencias', {
        'ordenServicio': orden,
        'subsidiaria': subsidiaria,
      }, timeout: timeoutConsulta);
    } on ApiException catch (e) {
      if (e.statusCode == 400 &&
          (e.serverMessage ?? '').contains(ChequeoFormMapper.sinDatos)) {
        return null;
      }
      rethrow;
    }
  }

  UserSession _sesionActiva() {
    final s = sesion();
    if (s == null) {
      throw const ApiException('Tu sesión terminó. Vuelve a iniciar sesión.');
    }
    return s;
  }

  // --- Sin API todavía: datos de ejemplo ---
  @override
  Future<List<Technician>> fetchTecnicos() => datosEjemplo.fetchTecnicos();

  @override
  Future<List<String>> fetchTalleres() => datosEjemplo.fetchTalleres();

  @override
  Future<List<String>> fetchCatalogoNovedad() =>
      datosEjemplo.fetchCatalogoNovedad();

  @override
  Future<List<String>> fetchCatalogoNovedadComercial() =>
      datosEjemplo.fetchCatalogoNovedadComercial();

  @override
  Future<List<String>> fetchEstadosDispositivo() =>
      datosEjemplo.fetchEstadosDispositivo();

  @override
  Future<List<String>> fetchEstadosOrden() => datosEjemplo.fetchEstadosOrden();

  @override
  Future<List<String>> fetchCalificaciones() =>
      datosEjemplo.fetchCalificaciones();

  @override
  Future<DeviceInfo> fetchDispositivoDemo() =>
      datosEjemplo.fetchDispositivoDemo();

  @override
  Future<List<QualityParam>> fetchParamsVehiculo() =>
      datosEjemplo.fetchParamsVehiculo();

  @override
  Future<List<QualityParam>> fetchParamsProducto() =>
      datosEjemplo.fetchParamsProducto();

  @override
  Future<List<ServiceItem>> fetchServicios() => datosEjemplo.fetchServicios();

  @override
  Future<List<ServiceOrder>> fetchAllOrders() => datosEjemplo.fetchAllOrders();

  @override
  Future<List<WorkOrder>> fetchWorkOrders({
    String os = '',
    DateTime? desde,
    DateTime? hasta,
  }) => datosEjemplo.fetchWorkOrders(os: os, desde: desde, hasta: hasta);

  @override
  Future<List<SalidaRow>> fetchSalidaRows({
    DateTime? desde,
    DateTime? hasta,
  }) async => SalidaMapper.lista(
    await _recepcionGeneral(SalidaMapper.opcionLista, desde, hasta),
  );

  @override
  Future<SalidaConteos> fetchSalidaConteos({
    DateTime? desde,
    DateTime? hasta,
  }) async => SalidaMapper.conteos(
    await _recepcionGeneral(SalidaMapper.opcionConteos, desde, hasta),
  );

  Future<dynamic> _recepcionGeneral(
    String opcion,
    DateTime? desde,
    DateTime? hasta,
  ) {
    final s = _sesionActiva();
    return api.get(
      'ConsultaRecepcionGeneral',
      SalidaMapper.parametros(
        opcion: opcion,
        usuario: s.usuarioId,
        subsidiaria: s.subsidiaria.codigo,
        desde: desde,
        hasta: hasta,
      ),
      timeout: timeoutConsulta,
    );
  }

  /// Como Android `GenerarRecepcionActaVehiculo(usuario, cédula, OS,
  /// vehículo, firma, envio)` más la subsidiaria. Es un GET que escribe:
  /// genera la salida; el acta con la firma va después por
  /// [generarDocumentoPdf].
  @override
  Future<String> generarSalida(SalidaRow r) async {
    final s = _sesionActiva();
    final q = SalidaMapper.generar(
      r,
      usuario: s.usuarioId,
      subsidiaria: s.subsidiaria.codigo,
    );
    final resp = await api.get(
      'GenerarEntregaVehiculo',
      q,
      timeout: timeoutGuardado,
    );
    final texto = resp == null ? '' : (resp is String ? resp : jsonEncode(resp));
    _lanzarSiError(texto);
    return texto;
  }

  /// El backend arma el PDF con la firma: puede tardar como un guardado.
  @override
  Future<String> generarDocumentoPdf(Map<String, String> dto) async {
    final texto = await _postTexto(
      'GenerarDocumentoPdf',
      dto,
      timeout: timeoutGuardado,
    );
    _lanzarSiError(texto);
    return texto;
  }

  /// Primero la opción 3, que trae el `codigovehiculo`; luego la 1 y la 2 en
  /// paralelo con ese `vehiculo`.
  @override
  Future<ControlConsulta> fetchControlCalidad(String os) async {
    final s = _sesionActiva();
    Future<dynamic> q(String opcion, {String vehiculo = ''}) => api.get(
      'ConsultarDatosControlNetsuite',
      ControlCalidadMapper.parametros(
        opcion: opcion,
        os: os,
        usuario: s.usuarioId,
        subsidiaria: s.subsidiaria.codigo,
        vehiculo: vehiculo,
      ),
      timeout: timeoutConsulta,
    );
    final dispositivo = ControlCalidadMapper.dispositivo(
      await q(ControlCalidadMapper.opcionDispositivo),
    );
    final vehiculo = dispositivo?.codigoVehiculo ?? '';
    final r = await Future.wait<dynamic>([
      q(ControlCalidadMapper.opcionOrdenes, vehiculo: vehiculo),
      q(ControlCalidadMapper.opcionParametros, vehiculo: vehiculo),
    ]);
    return ControlConsulta(
      ordenes: ControlCalidadMapper.ordenes(r[0]),
      parametros: ControlCalidadMapper.parametrosCalificar(r[1]),
      dispositivo: dispositivo,
    );
  }

  /// Como Android: `ConsultarDatosControl` opciones 1, 2 y 5 y
  /// `ConsultarComando`, en paralelo. Un error no corta la búsqueda: queda en
  /// su respuesta.
  @override
  Future<ControlSupervisorExtra> fetchControlSupervisor(
    ControlConsulta c,
  ) async {
    final s = _sesionActiva();
    final sub = s.subsidiaria.codigo;
    Future<ControlRespuesta> crudo(String ruta, Map<String, String> q) async {
      try {
        return ControlCalidadMapper.respuesta(
          await api.get(ruta, q, timeout: timeoutConsulta),
        );
      } on ApiException catch (e) {
        final cuerpo = (e.cuerpo ?? '').trim();
        return ControlRespuesta(
          resumen: e.statusCode == null
              ? e.message
              : 'HTTP ${e.statusCode} · ${cuerpo.isEmpty ? '(cuerpo vacío)' : cuerpo}',
          texto: cuerpo,
          conDatos: false,
        );
      }
    }

    Map<String, String> control(String opcion) =>
        ControlCalidadMapper.parametrosControl(
          opcion: opcion,
          c: c,
          usuario: s.usuarioId,
          subsidiaria: sub,
        );
    final r = await Future.wait([
      crudo('ConsultarDatosControl',
          control(ControlCalidadMapper.opcionVehiculo3s)),
      crudo('ConsultarDatosControl',
          control(ControlCalidadMapper.opcionCombo3s)),
      crudo('ConsultarDatosControl',
          control(ControlCalidadMapper.opcionFotos3s)),
      crudo(
        'ConsultarComando',
        ControlCalidadMapper.parametrosComando(
          c: c,
          usuario: s.usuarioId,
          subsidiaria: sub,
        ),
      ),
    ]);
    return ControlSupervisorExtra(
      vehiculo: r[0],
      combo: r[1],
      fotos: r[2],
      comandosRespuesta: r[3],
      comandos: r[3].conDatos ? ControlCalidadMapper.comandos(r[3].texto) : const [],
      paramsVehiculo: ControlCalidadMapper.paramsVehiculo(r[0].texto),
      calificaciones: ControlCalidadMapper.calificaciones(r[1].texto),
      fotosTecnico: _volcarFotos(ControlCalidadMapper.fotos(r[2].texto)),
    );
  }

  List<ControlFoto> _volcarFotos(List<ControlFoto> fotos) {
    for (var i = 0; i < fotos.length; i++) {
      _volcarBase64('recibido ConsultarDatosControl opcion=5 foto ${i + 1} '
          'orden_servicio=${fotos[i].ordenServicio}', fotos[i].imagen);
    }
    return fotos;
  }

  /// En modo debug, base64 completo en logcat (`[B64]`, en trozos) para
  /// comparar lo enviado con lo recibido; la traza `[API]` solo lo resume.
  static void _volcarBase64(String titulo, String base64) {
    if (!AppConfig.modoDebug) return;
    const trozo = 800;
    debugPrint('[B64] INICIO $titulo · ${base64.length} caracteres');
    for (var i = 0; i < base64.length; i += trozo) {
      final fin = i + trozo < base64.length ? i + trozo : base64.length;
      debugPrint('[B64]~ ${base64.substring(i, fin)}');
    }
    debugPrint('[B64] FIN $titulo');
  }

  /// Foto con origen CDC; [orden] es el número de la OS y [ordenServicio]
  /// el `idordenservicio`.
  @override
  Future<void> enviarFotoControl({
    required String orden,
    required String ordenServicio,
    required int secuencial,
    required String base64,
    String comentario = '',
  }) async {
    final s = _sesionActiva();
    _volcarBase64('enviado ImagentoServerRecepcion CDC orden=$orden '
        'secuencial=$secuencial', base64);
    final r = await api.post(
      'ImagentoServerRecepcion',
      ControlCalidadMapper.foto(
        orden: orden,
        ordenServicio: ordenServicio,
        usuario: s.usuarioId,
        subsidiaria: s.subsidiaria.codigo,
        secuencial: secuencial,
        base64: base64,
        comentario: comentario,
      ),
      timeout: timeoutFoto,
    );
    _validarFoto(r);
  }

  /// La respuesta solo está declarada como string; se devuelve tal cual y
  /// `"mensaje": "Error …"` es error.
  @override
  Future<String> guardarCabecera(Map<String, String> dto) async {
    final texto = await _postTexto('GuardarCabecera', dto);
    _lanzarSiError(texto);
    return texto;
  }

  /// Responde `{statusCode, isSuccess, messages, result}` (según la traza de
  /// Android); se muestra `result`.
  @override
  Future<String> ejecutarComando(Map<String, String> dto) async {
    final texto = await _postTexto(
      'EjecutarComando',
      dto,
      timeout: timeoutGuardado,
    );
    return ControlCalidadMapper.resultadoComando(texto);
  }

  /// Fuera del circuit breaker: si esta ruta falla, no debe bloquear los
  /// guardados reales. La respuesta no se usa.
  @override
  Future<void> actualizarOrden(
    EventoOrden evento, {
    required String ordenId,
    required String orden,
  }) async {
    try {
      final s = _sesionActiva();
      await api.post(
        'ActualizarOrden',
        {
          'subsidiaria': s.subsidiaria.codigo,
          'ordenid': ordenId,
          'orden': orden,
          'estado': evento.estado,
          'accion': 'orden',
        },
        timeout: timeoutEscritura,
        usarBreaker: false,
      );
    } on ApiException catch (e) {
      if (kDebugMode || AppConfig.modoDebug) {
        debugPrint('[ActualizarOrden] ${evento.estado} $orden → no se '
            'registró: ${e.message}');
      }
    }
  }
}
