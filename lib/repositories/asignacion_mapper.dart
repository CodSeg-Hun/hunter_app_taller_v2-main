import '../core/app_dates.dart';
import '../models/workshop_models.dart';
import 'json_campos.dart';

/// Parámetros y respuestas de Asignación de Técnico:
/// `GET /ConsultatecnicoAsignar` (combos) y `GET /ConsultaSupervisor` (lista).
class AsignacionMapper {
  AsignacionMapper._();

  /// `opcion` de ConsultatecnicoAsignar.
  static const comboTecnicos = '4';
  static const comboTalleres = '6';

  /// `opcion` de ConsultaSupervisor: normal / solo O/S recepcionadas.
  static const opcionNormal = '7';
  static const opcionRecepcionadas = '23';

  /// `opcion` de GuardartecnicoAsignadoSysHunter.
  static const opcionGuardar = '8';

  /// Código del API para "sin asignar" / "todos" en combos y filas.
  static const _sinCodigo = '0';

  /// Query de ConsultaSupervisor. [os] admite "OS1025…" o solo dígitos; sin
  /// número se envía "0" (nunca "OS" solo: el servidor falla). Fechas
  /// `dd/MM/yyyy`; sin fecha, hoy.
  static Map<String, String> parametros({
    required String usuario,
    required String subsidiaria,
    String os = '',
    String taller = '',
    bool soloRecepcionada = false,
    DateTime? desde,
    DateTime? hasta,
  }) {
    final numero = os.replaceAll(RegExp(r'[^0-9]'), '');
    return {
      'fechaini': AppDates.fmt(desde ?? AppDates.hoy),
      'fechafin': AppDates.fmt(hasta ?? desde ?? AppDates.hoy),
      'ordenServicio': numero.isEmpty ? _sinCodigo : 'OS$numero',
      'opcion': soloRecepcionada ? opcionRecepcionadas : opcionNormal,
      'taller': taller.isEmpty ? Taller.codigoTodos : taller,
      'usuario': usuario,
      'subsidiaria': subsidiaria,
    };
  }

  /// Cuerpo de `POST /GuardartecnicoAsignadoSysHunter` (`GuardarTecnicoDTO`).
  /// SIN ASIGNAR se envía como "0" y con los indicadores en "N".
  /// `orderServicio`/`orderTrabajo` llevan los ids y `ordenServicioNetsuite`/
  /// `ordenTrabajoNetsuite` los nombres; vehículo y cliente, el mismo id en
  /// ambos.
  static Map<String, String> guardar(
    WorkOrder w, {
    required Technician tecnico,
    required bool fueraTaller,
    required bool fueraCiudad,
    required String usuario,
    required String subsidiaria,
  }) {
    final asignado = tecnico.code.isNotEmpty;
    return {
      'opcion': opcionGuardar,
      'usuario': usuario,
      // Id interno (3454477): con el número de OS el servidor responde 500.
      'orderServicio': w.idOrdenServicio,
      // Id de la O/T (172421): con el nombre ("OT0000172580") responde 500.
      'orderTrabajo': w.idOrdenTrabajo,
      'vehiculo': w.idVehiculo,
      'cliente': w.idCliente,
      // Android manda la familia del producto; el `grupo` de la fila viene
      // vacío.
      'grupo': w.familia,
      'taller': w.idTaller,
      'atencionturno': w.idTurno,
      'tecnico': asignado ? tecnico.code : _sinCodigo,
      'tallerFuera': asignado && fueraTaller ? 'S' : 'N',
      'tallerCiudad': asignado && fueraCiudad ? 'S' : 'N',
      'ordenServicioNetsuite': w.os, // "OS1025141923"
      'ordenTrabajoNetsuite': w.ot, // "OT0000172580"
      'VehiculoNetsuite': w.idVehiculo,
      'clienteNetsuite': w.idCliente,
      'subsidiaria': subsidiaria,
    };
  }

  /// Pares código/descripción de `{"respuesta": [...]}` (descripción sin
  /// espacios al final). Un formato inesperado se trata como lista vacía.
  static List<({String codigo, String descripcion})> combo(dynamic data) {
    final lista = campo(decodificarJson(data), 'respuesta');
    if (lista is! List) return const [];
    return [
      for (final c in lista)
        if (c is Map)
          (codigo: texto(c, 'codigo'), descripcion: texto(c, 'descripcion')),
    ];
  }

  /// Combo Taller con "TODOS LOS TALLERES" primero (el API lo envía al final).
  static List<Taller> talleres(dynamic data) {
    final todos = [
      for (final c in combo(data))
        Taller(codigo: c.codigo, nombre: c.descripcion),
    ];
    return [...todos.where((t) => t.todos), ...todos.where((t) => !t.todos)];
  }

  /// Técnicos para asignar, sin "SIN ASIGNAR" (la pantalla lo agrega primero
  /// como [Technician.sinAsignar]).
  static List<Technician> tecnicos(dynamic data) => [
    for (final c in combo(data))
      if (c.codigo.isNotEmpty && c.codigo != _sinCodigo)
        Technician(code: c.codigo, name: c.descripcion),
  ];

  /// O/Trabajo de `{"results": [...]}`, una por fila.
  static List<WorkOrder> lista(dynamic data) {
    final results = campo(decodificarJson(data), 'results');
    if (results is! List) return const [];
    return [
      for (final r in results)
        if (r is Map) ordenTrabajo(r),
    ];
  }

  static WorkOrder ordenTrabajo(Map m) => WorkOrder(
    ot: texto(m, 'ordenTrabajo'),
    os: texto(m, 'ordenservicio'),
    tipoTrabajo: texto(m, 'tipoTrabajo'),
    productos: texto(m, 'producto'),
    concesionario: texto(m, 'concesionario'),
    comentario: texto(m, 'comentario'),
    cliente: texto(m, 'cliente'),
    identificacion: texto(m, 'identificacion'),
    vehiculo: texto(m, 'vehiculo'),
    idOrdenServicio: texto(m, 'idOrdenServicio'),
    idOrdenTrabajo: texto(m, 'idOrdenTrabajo'),
    idVehiculo: texto(m, 'idVehiculo'),
    idCliente: texto(m, 'idCliente'),
    grupo: texto(m, 'grupo'),
    familia: texto(m, 'familia'),
    recepcionado: _recepcionado(m),
    idTaller: texto(m, 'idTaller'),
    idTurno: texto(m, 'idTurno'),
    tecnico: tecnico(m),
    fueraTaller: _si(texto(m, 'fueraTaller')),
    fueraCiudad: _si(texto(m, 'fueraCiudad')),
  );

  /// Técnico de la fila; `idtecnico` "0" o vacío = [Technician.sinAsignar].
  static Technician tecnico(Map m) {
    final id = texto(m, 'idtecnico');
    if (id.isEmpty || id == _sinCodigo) return Technician.sinAsignar;
    return Technician(code: id, name: texto(m, 'tecnico'));
  }

  static bool _si(String s) => s.toUpperCase() == 'S';

  /// `recepcionado` de ConsultaData (bool o texto). ConsultaSupervisor no lo
  /// trae: se asume `true` para no cambiar su flujo.
  static bool _recepcionado(Map m) {
    final v = campo(m, 'recepcionado');
    if (v == null) return true;
    return v == true || v.toString().toLowerCase() == 'true';
  }
}
