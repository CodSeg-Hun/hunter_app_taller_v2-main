import 'dart:convert';

import '../models/control_calidad.dart';
import 'api_client.dart';
import 'json_campos.dart';

/// Control de Calidad, como Android: `ConsultarDatosControlNetsuite` (opción 1
/// O/T chequeadas, 2 parámetros, 3 cliente/vehículo/dispositivo; el RESTlet
/// solo devuelve O/T Chequeadas que no sean LOJACK), `ImagentoServerRecepcion`
/// (fotos `CDC`) y `GuardarCabecera`. Todas llevan `subsidiaria`, que Android
/// no enviaba.
class ControlCalidadMapper {
  ControlCalidadMapper._();

  static const opcionOrdenes = '1';
  static const opcionParametros = '2';
  static const opcionDispositivo = '3';

  /// `origen` de las fotos del técnico.
  static const origenFotos = 'CDC';

  /// Calificación que entra en `listadocalificar`.
  static const calMarcada = '002';

  /// Combo si `ConsultarDatosControl` opción 2 no responde: solo los códigos
  /// del RESTlet (`cal` "001") y de Android ("002"), sin descripción.
  static const calificacionesSinCombo = [
    ControlCalificacion(codigo: '001', descripcion: ''),
    ControlCalificacion(codigo: calMarcada, descripcion: ''),
  ];

  /// "OS1025141809", "1025141809" → "1025141809": el RESTlet busca por el
  /// texto de la OS (*contains*).
  static String numeroOs(String os) => os.replaceAll(RegExp(r'[^0-9]'), '');

  /// Un dato del resumen del vehículo de la opción 3 ("PLC.:… MOT.:…
  /// CHA.:… MAR.:… TIP.:… MOD.:… COL.:…"): [clave] = "MAR", "MOD", "CHA"…
  static String datoVehiculo(String vehiculo, String clave) {
    final m = RegExp(
      '$clave\\.?:\\s*(.*?)\\s*(?=\\s[A-Z]{3}\\.?:|\$)',
    ).firstMatch(vehiculo);
    return m?.group(1)?.trim() ?? '';
  }

  /// [vehiculo] = `codigovehiculo` de la opción 3 (vacío en la propia opción
  /// 3). El RESTlet no lo usa, pero se envía igual.
  static Map<String, String> parametros({
    required String opcion,
    required String os,
    required String usuario,
    required String subsidiaria,
    String vehiculo = '',
  }) => {
    'ordenservicio': numeroOs(os),
    'vehiculo': vehiculo,
    'usuario': usuario,
    'opcion': opcion,
    'subsidiaria': subsidiaria,
  };

  static List<Map> _filas(dynamic data) {
    final results = campo(decodificarJson(data), 'results');
    if (results is! List) return const [];
    // La fila de error del RESTlet trae todo vacío: se descarta.
    return [
      for (final r in results)
        if (r is Map && r.values.any((v) => '$v'.trim().isNotEmpty)) r,
    ];
  }

  static List<ControlOT> ordenes(dynamic data) => [
    for (final m in _filas(data))
      ControlOT(
        idOrdenServicio: texto(m, 'idordenservicio'),
        ordenServicio: texto(m, 'ordenservicio'),
        fecha: texto(m, 'fecha'),
        grupoTrabajo: texto(m, 'grupoTrabajo'),
        item: texto(m, 'item'),
        descripcion: texto(m, 'descripcion'),
        idUsuarioChequeo: texto(m, 'idusuariochequeo'),
        usuarioChequeo: texto(m, 'usuariochequeo'),
        idOrdenTrabajo: texto(m, 'idordentrabajo'),
        ordenTrabajo: texto(m, 'ordentrabajo'),
        estadoOT: texto(m, 'estadoOT'),
        accion: texto(m, 'accion'),
      ),
  ];

  /// Los parámetros empiezan sin elegir ("Seleccione"): se ignora el `cal`
  /// "001" que el RESTlet pone fijo para que el supervisor califique cada uno.
  static List<ControlParametro> parametrosCalificar(dynamic data) => [
    for (final m in _filas(data))
      ControlParametro(
        secuencial: texto(m, 'secuencial'),
        item: texto(m, 'item'),
        parametro: texto(m, 'par'),
        tipo: texto(m, 'tpar'),
        sucursal: texto(m, 'sucursal'),
        ordenTrabajo: texto(m, 'ordentrabajo'),
        cal: '',
      ),
  ];

  static ControlDispositivo? dispositivo(dynamic data) {
    final filas = _filas(data);
    if (filas.isEmpty) return null;
    final m = filas.first;
    return ControlDispositivo(
      idCliente: texto(m, 'idcliente'),
      identificacion: texto(m, 'identificacion'),
      cliente: texto(m, 'cliente'),
      codigoVehiculo: texto(m, 'codigovehiculo'),
      vehiculo: texto(m, 'vehiculo'),
      producto: texto(m, 'producto'),
      tipoTrabajo: texto(m, 'tipotrabajo'),
      trabajo: texto(m, 'trabajo'),
      serie: texto(m, 'serie'),
      idModelo: texto(m, 'idmodelo'),
      modelo: texto(m, 'modelo'),
      idMarca: texto(m, 'idmarca'),
      marca: texto(m, 'marca'),
      vid: texto(m, 'vid'),
    );
  }

  /// Cuerpo de `POST /ImagentoServerRecepcion` para una foto del técnico.
  /// [orden] es el número de la OS sin "OS" (1025141940) y [ordenServicio]
  /// el id (`idordenservicio`, 3447728).
  static Map<String, String> foto({
    required String orden,
    required String ordenServicio,
    required String usuario,
    required String subsidiaria,
    required int secuencial,
    required String base64,
    String comentario = '',
  }) => {
    'orden': orden,
    'ordenservicio': ordenServicio,
    'usuario': usuario,
    'archivobit': base64,
    'origen': origenFotos,
    'secuencial': '$secuencial',
    'subsidiaria': subsidiaria,
    if (comentario.isNotEmpty) 'comentario': comentario,
  };

  /// Los parámetros agrupados por `secuencial`, en el orden en que llegan:
  /// con varias O/T la opción 2 repite los mismos 10 parámetros por item, y
  /// se califican una vez para todas.
  static List<List<ControlParametro>> porParametro(
    List<ControlParametro> ps,
  ) {
    final grupos = <String, List<ControlParametro>>{};
    for (final p in ps) {
      final clave = p.secuencial.isEmpty ? p.parametro : p.secuencial;
      grupos.putIfAbsent(clave, () => []).add(p);
    }
    return grupos.values.toList();
  }

  /// `listadocalificar`: "secuencial-item" de los parámetros con "002",
  /// separados por coma (Android `ListadoCalificar`).
  static String listadoCalificar(List<ControlParametro> ps) => [
    for (final p in ps)
      if (p.cal == calMarcada) '${p.secuencial}-${p.item}',
  ].join(',');

  /// `listadovehiculo`: parámetros del vehículo con "002", separados por
  /// coma (Android `ListadoVehiculo` con `getSecuencia()`). Si `secuencial`
  /// llega vacío, se usa `codigo`.
  static String listadoVehiculo(List<ControlParamVehiculo> ps) => [
    for (final p in ps)
      if (p.calificacion == calMarcada)
        p.secuencial.isNotEmpty ? p.secuencial : p.codigo,
  ].join(',');

  /// Cuerpo de `POST /GuardarCabecera` (`GuardarServicioDTO`): `orden` es el
  /// número de la OS sin "OS" (1025141940), no el id; luego usuario, id del
  /// vehículo, sucursal, ListadoVehiculo y ListadoCalificar.
  static Map<String, String> cabecera({
    required ControlConsulta c,
    required String usuario,
    required String subsidiaria,
    String listadoVehiculo = '',
  }) => {
    'orden': c.ordenes.isEmpty ? '' : numeroOs(c.ordenes.first.ordenServicio),
    'usuario': usuario,
    'vehiculo': c.dispositivo?.codigoVehiculo ?? '',
    'sucursal': c.parametros.isEmpty ? '' : c.parametros.first.sucursal,
    'listadovehiculo': listadoVehiculo,
    'listadocalificar': listadoCalificar(c.parametros),
    'subsidiaria': subsidiaria,
    'opcion': '',
    'vid': '',
    'idproducto': '',
    'idcomando': '',
    'idtipo': '',
    'datami': '',
    'origen': '',
  };

  /// `opcion` de EjecutarComando.
  static const opcionEjecutar = '3';

  /// `origen` de los comandos.
  static const origenComando = 'M';

  /// Filas de `ConsultarComando` (forma de la traza de Android).
  static List<ControlComando> comandos(dynamic data) => [
    for (final m in _filas(data))
      ControlComando(
        vid: texto(m, 'vid'),
        codigoProducto: texto(m, 'codigoProducto'),
        codigoTipoDispositivo: texto(m, 'codigoTipoDispositivo'),
        codigoComando: texto(m, 'codigoComando'),
        nombreComando: texto(m, 'nombreComando'),
      ),
  ];

  /// Cuerpo de `POST /EjecutarComando` (`GuardarServicioDTO`), como Android
  /// `EjecutandoComando("3", usuario, vid, producto, comando, tipo, datAmi
  /// "", id de orden, "M")`. El comando va a la unidad real.
  static Map<String, String> ejecutarComando({
    required ControlComando cmd,
    required String orden,
    required String usuario,
    required String subsidiaria,
  }) => {
    'orden': orden,
    'usuario': usuario,
    'vehiculo': '',
    'sucursal': '',
    'listadovehiculo': '',
    'listadocalificar': '',
    'subsidiaria': subsidiaria,
    'opcion': opcionEjecutar,
    'vid': cmd.vid,
    'idproducto': cmd.codigoProducto,
    'idcomando': cmd.codigoComando,
    'idtipo': cmd.codigoTipoDispositivo,
    'datami': '',
    'origen': origenComando,
  };

  /// `ConsultarDatosControl` (3S): opción 1 datos del vehículo, 2 combo de
  /// calificación, 5 fotos del técnico.
  static const opcionVehiculo3s = '1';
  static const opcionCombo3s = '2';
  static const opcionFotos3s = '5';

  /// `empresa`: el Swagger la pide y el Android no la pasa; `001` es el
  /// `empresaid` que trae ConsultaRecepcion.
  static const empresa = '001';

  static Map<String, String> parametrosControl({
    required String opcion,
    required ControlConsulta c,
    required String usuario,
    required String subsidiaria,
  }) => {
    'usuario': usuario,
    'ordenServicio': c.ordenes.isEmpty ? '' : c.ordenes.first.idOrdenServicio,
    'vehiculo': c.dispositivo?.codigoVehiculo ?? '',
    'empresa': empresa,
    'opcion': opcion,
    'subsidiaria': subsidiaria,
  };

  /// `opcion` de ConsultarComando (con "1" el servidor responde 500).
  static const opcionComando = '2';

  /// Query de `GET /ConsultarComando` con los datos de la opción 3, como
  /// Android `ConsultarDispositivoComando`.
  static Map<String, String> parametrosComando({
    required ControlConsulta c,
    required String usuario,
    required String subsidiaria,
  }) => {
    'opcion': opcionComando,
    'usuario': usuario,
    'vehiculo': c.dispositivo?.codigoVehiculo ?? '',
    'producto': c.dispositivo?.trabajo ?? '',
    'marca': c.dispositivo?.idMarca ?? '',
    'modelo': c.dispositivo?.idModelo ?? '',
    'datami': '',
    'orden': c.ordenes.isEmpty ? '' : c.ordenes.first.idOrdenServicio,
    'origen': origenComando,
    'subsidiaria': subsidiaria,
  };

  /// Respuesta cruda → [ControlRespuesta]: `{}`, `[]` o `{"results":[]}`
  /// cuentan como "sin datos".
  static ControlRespuesta respuesta(dynamic data) {
    final texto = data == null
        ? ''
        : data is String
        ? data.trim()
        : jsonEncode(data);
    final d = decodificarJson(data);
    final results = campo(d, 'results') ?? campo(d, 'respuesta');
    final vacia = texto.isEmpty ||
        (d is Map && d.isEmpty) ||
        (d is List && d.isEmpty) ||
        (results is List && results.isEmpty);
    return ControlRespuesta(
      resumen: 'HTTP 200 · ${vacia ? (texto.isEmpty ? '(vacío)' : texto) : 'con datos'}',
      texto: texto,
      conDatos: !vacia,
    );
  }

  /// Filas de `{"respuesta": [...]}` (forma de ConsultarDatosControl, 3S).
  static List<Map> _filas3s(dynamic data) {
    final r = campo(decodificarJson(data), 'respuesta');
    return r is List ? [for (final x in r) if (x is Map) x] : const [];
  }

  /// Opción 1: parámetros del vehículo. El código puede llegar en `codigo` o
  /// en `secuencial` (el backend cambió de uno a otro): se acepta la fila con
  /// cualquiera de los dos o con descripción.
  static List<ControlParamVehiculo> paramsVehiculo(dynamic data) => [
    for (final m in _filas3s(data))
      if (texto(m, 'codigo').isNotEmpty ||
          texto(m, 'secuencial').isNotEmpty ||
          texto(m, 'descripcion').isNotEmpty)
        ControlParamVehiculo(
          codigo: texto(m, 'codigo').isNotEmpty
              ? texto(m, 'codigo')
              : texto(m, 'secuencial'),
          descripcion: texto(m, 'descripcion'),
          tipoParametro: texto(m, 'tipoParametro'),
          secuencial: texto(m, 'secuencial'),
          calificacion: texto(m, 'calificacion').isEmpty
              ? '000'
              : texto(m, 'calificacion'),
        ),
  ];

  /// Código "sin calificar": nunca se ofrece ni se acepta como elección.
  static const sinCalificar = '000';

  /// Opción 2: combo de calificación. Solo 001 BUENO y 002 MALO; el 000 de
  /// descripción vacía nunca se devuelve.
  static List<ControlCalificacion> calificaciones(dynamic data) => [
    for (final m in _filas3s(data))
      if (texto(m, 'codigo').isNotEmpty &&
          texto(m, 'codigo') != sinCalificar &&
          texto(m, 'descripcion').isNotEmpty)
        ControlCalificacion(
          codigo: texto(m, 'codigo'),
          descripcion: texto(m, 'descripcion'),
        ),
  ];

  /// Opción 5: fotos del técnico (base64).
  static List<ControlFoto> fotos(dynamic data) => [
    for (final m in _filas3s(data))
      if (texto(m, 'imagen').isNotEmpty)
        ControlFoto(
          imagen: texto(m, 'imagen'),
          origen: texto(m, 'origen'),
          ordenServicio: texto(m, 'orden_servicio'),
          tecnicoId: texto(m, 'tecnicoid'),
        ),
  ];

  /// Respuesta de EjecutarComando (traza de Android):
  /// `{"statusCode":200,"isSuccess":true,"messages":"Grabado con exito",
  /// "result":"1Comando enviado con éxito a la unidad.Unidad Bloqueada."}`.
  /// Devuelve `result`; con `isSuccess` false lanza [ApiException].
  static String resultadoComando(dynamic data) {
    final texto = data == null ? '' : (data is String ? data.trim() : jsonEncode(data));
    final d = decodificarJson(data);
    final ok = campo(d, 'isSuccess');
    final mensajes = campo(d, 'messages');
    final mensaje = mensajes is List ? mensajes.join(' ') : '${mensajes ?? ''}';
    if (ok == false || ok?.toString().toLowerCase() == 'false') {
      throw ApiException(
        mensaje.trim().isEmpty ? 'El comando no se ejecutó.' : mensaje.trim(),
        statusCode: 200,
        cuerpo: texto,
      );
    }
    final result = texto.isEmpty ? '' : '${campo(d, 'result') ?? ''}'.trim();
    return result.isNotEmpty ? result : texto;
  }
}