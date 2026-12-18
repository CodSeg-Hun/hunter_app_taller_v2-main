import '../data/mock_orders.dart';
import '../data/mock_workshop.dart';
import '../models/chequeo_detalle.dart';
import '../models/control_calidad.dart';
import '../models/reception_models.dart';
import '../models/workshop_models.dart';
import 'chequeo_mapper.dart';
import 'control_calidad_mapper.dart';
import 'taller_repository.dart';

/// Implementación de [TallerRepository] con los datos de ejemplo en memoria
/// ([MockOrders] / [MockWorkshop]), con un pequeño retardo que imita la red.
class MockTallerRepository implements TallerRepository {
  const MockTallerRepository();

  /// Retardo que imita una respuesta de red.
  static const Duration _latency = Duration(milliseconds: 120);

  Future<T> _reply<T>(T value) async {
    await Future<void>.delayed(_latency);
    return value;
  }

  // --- Catálogos ---
  @override
  Future<List<Technician>> fetchTecnicos() => _reply(MockWorkshop.tecnicos);

  @override
  Future<List<String>> fetchTalleres() => _reply(MockWorkshop.talleres);

  @override
  Future<List<String>> fetchCatalogoNovedad() =>
      _reply(MockWorkshop.catalogoNovedad);

  @override
  Future<List<String>> fetchCatalogoNovedadComercial() =>
      _reply(MockWorkshop.catalogoNovedadComercial);

  @override
  Future<List<String>> fetchEstadosDispositivo() =>
      _reply(MockWorkshop.estadosDispositivo);

  @override
  Future<List<String>> fetchEstadosOrden() =>
      _reply(MockWorkshop.estadosOrden);

  @override
  Future<List<String>> fetchCalificaciones() =>
      _reply(MockWorkshop.calificaciones);

  @override
  Future<DeviceInfo> fetchDispositivoDemo() =>
      _reply(MockWorkshop.dispositivoDemo);

  @override
  Future<List<QualityParam>> fetchParamsVehiculo() =>
      _reply(MockWorkshop.paramsVehiculo());

  @override
  Future<List<QualityParam>> fetchParamsProducto() =>
      _reply(MockWorkshop.paramsProducto());

  @override
  Future<List<ServiceItem>> fetchServicios() =>
      _reply(MockWorkshop.servicios());

  @override
  Future<List<ServiceOrder>> fetchAllOrders() => _reply(MockOrders.all);

  // --- Consultas dinámicas ---
  @override
  bool get recepcionRequiereCriterio => false;

  @override
  Future<List<ServiceOrder>> searchOrders({
    String placa = '',
    String identificacion = '',
    String os = '',
  }) =>
      _reply(MockOrders.search(
        placa: placa,
        identificacion: identificacion,
        os: os,
      ));

  /// Accesorios de ejemplo; instancias nuevas por orden (su estado se edita).
  @override
  Future<List<Accessory>> fetchAccesorios(ServiceOrder order) => _reply([
        for (final n in const [
          'RADIO',
          'MANUAL CARRO',
          'LLANTA DE EMERGENCIA',
          'GATA',
          'JUEGO DE HERRAMIENTAS',
          'TRIANGULOS DE SEGURIDAD',
          'EXTINTOR',
          'BOTIQUIN',
          'TAPETES',
          'ALFOMBRAS',
        ])
          Accessory(n),
      ]);

  @override
  Future<void> enviarFoto({
    required String orden,
    required String usuario,
    required String subsidiaria,
    required int secuencial,
    required String base64,
    String comentario = '',
  }) => _reply(null);

  @override
  Future<void> enviarFotoChequeo({
    required String orden,
    required String usuario,
    required String subsidiaria,
    required String base64,
  }) => _reply(null);

  @override
  Future<String> enviarEmailFoto(Map<String, String> query) =>
      _reply('Correo de fotos enviado (demo, no se envió).');

  @override
  Future<String> guardarRecepcion(Map<String, String> dto) =>
      _reply('Recepción registrada (demo, no se envió).');

  /// "TODOS LOS TALLERES" (primero) = código 0; el resto, su posición.
  @override
  Future<List<Taller>> fetchTalleresAsignacion() => _reply([
    for (var i = 0; i < MockWorkshop.talleres.length; i++)
      Taller(codigo: '$i', nombre: MockWorkshop.talleres[i]),
  ]);

  @override
  Future<List<Technician>> fetchTecnicosAsignar() =>
      _reply(MockWorkshop.tecnicos);

  /// Los datos de ejemplo no tienen taller ni estado de recepción por
  /// O/Trabajo: se filtra solo por OS y fecha.
  @override
  Future<List<WorkOrder>> fetchAsignacion({
    String os = '',
    String taller = '',
    bool soloRecepcionada = false,
    DateTime? desde,
    DateTime? hasta,
  }) => fetchWorkOrders(os: os, desde: desde, hasta: hasta);

  @override
  Future<String> guardarAsignacion(
    WorkOrder w, {
    required Technician tecnico,
    required bool fueraTaller,
    required bool fueraCiudad,
  }) => _reply('Asignación guardada (demo, no se envió).');

  @override
  Future<List<Technician>> fetchTecnicosChequeo() => _reply([
    const Technician(code: '0', name: 'TODOS LOS TECNICOS'),
    ...MockWorkshop.tecnicos,
  ]);

  /// Los datos de ejemplo no tienen técnico por O/Trabajo: se filtra solo por
  /// OS y fecha.
  @override
  Future<List<WorkOrder>> fetchChequeos({
    required String tecnico,
    String os = '',
    DateTime? desde,
    DateTime? hasta,
  }) => fetchWorkOrders(os: os, desde: desde, hasta: hasta);

  @override
  Future<List<Novedad>> fetchNovedadesChequeo() => _reply([
    for (var i = 0; i < MockWorkshop.catalogoNovedad.length; i++)
      Novedad(codigo: '$i', descripcion: MockWorkshop.catalogoNovedad[i]),
  ]);

  /// La orden del directorio de ejemplo y los catálogos fijos.
  @override
  Future<DetalleChequeo> fetchDetalleChequeo(WorkOrder w) => _reply(
    DetalleChequeo(
      orden: MockOrders.all.where((o) => o.os == w.os).firstOrNull ??
          ChequeoMapper.ordenDesdeOt(w),
      servicios: MockWorkshop.servicios(),
      dispositivos: [
        ItemCombo(
          codigo: MockWorkshop.dispositivoDemo.serie,
          descripcion: MockWorkshop.dispositivoDemo.dispositivo,
        ),
      ],
      dispositivo: MockWorkshop.dispositivoDemo,
      estadosDispositivo: [
        for (final e in MockWorkshop.estadosDispositivo)
          ItemCombo(codigo: e, descripcion: e),
      ],
      estadosOrden: [
        for (final e in MockWorkshop.estadosOrden)
          ItemCombo(codigo: e, descripcion: e),
      ],
    ),
  );

  @override
  Future<DeviceInfo?> fetchDispositivoChequeo(WorkOrder w, ItemCombo d) =>
      _reply(MockWorkshop.dispositivoDemo);

  @override
  Future<String> guardarChequeo(Map<String, String> dto) =>
      _reply('Chequeo guardado (demo, no se envió).');

  @override
  Future<String> fetchRutaActa(WorkOrder w) => _reply('');

  @override
  Future<String> fetchRutaActaEntrega(SalidaRow r) => _reply('');

  @override
  Future<String> fetchRutaActaRecepcionMostrador(ServiceOrder order) =>
      _reply('');

  @override
  Future<String> grabarIncidencia(Map<String, String> query) =>
      _reply('Novedad guardada (demo, no se envió).');

  @override
  Future<String> guardarRecepcionTecnico(Map<String, String> dto) =>
      _reply('Comentario guardado (demo, no se envió).');

  @override
  Future<List<WorkOrder>> fetchWorkOrders({
    String os = '',
    DateTime? desde,
    DateTime? hasta,
  }) =>
      _reply(MockWorkshop.workOrdersByOs(os, desde: desde, hasta: hasta));

  @override
  Future<List<SalidaRow>> fetchSalidaRows({DateTime? desde, DateTime? hasta}) =>
      _reply(MockWorkshop.salidaRowsEnRango(desde, hasta));

  @override
  Future<SalidaConteos> fetchSalidaConteos({DateTime? desde, DateTime? hasta}) =>
      _reply(SalidaConteos.de(MockWorkshop.salidaRowsEnRango(desde, hasta)));

  @override
  Future<String> generarSalida(SalidaRow r) =>
      _reply('Acta de salida generada (demo, no se envió).');

  @override
  Future<String> generarDocumentoPdf(Map<String, String> dto) =>
      _reply('Acta con la firma generada (demo, no se envió).');

  /// Calidad en demo: la forma real de OS1025141809 con datos ficticios.
  @override
  Future<ControlConsulta> fetchControlCalidad(String os) {
    final n = ControlCalidadMapper.numeroOs(os);
    if (n.isEmpty) {
      return _reply(const ControlConsulta(
        ordenes: [],
        parametros: [],
        dispositivo: null,
      ));
    }
    const params = [
      ('001', '001 - ADECUADO TIEMPO DE TRABAJO', 'TEC'),
      ('002', '002 - APROPIADA SELECCIÓN DE CABLES', 'TEC'),
      ('004', '004 - CORRECTA COLOCACIÓN DE DE PARTES Y PIEZAS', 'PRO'),
      ('009', '009 - CORRECTA UBICACION DE GPS', 'PRO'),
    ];
    return _reply(ControlConsulta(
      ordenes: [
        ControlOT(
          idOrdenServicio: '3400001',
          ordenServicio: n,
          fecha: '23 NOVIEMBRE 2026',
          grupoTrabajo: 'AM',
          item: '13139',
          descripcion: 'VENT AUTOMEKANO BY HUNTER EQUIPO',
          idUsuarioChequeo: '2001',
          usuarioChequeo: 'E-0001 TECNICO DE PRUEBA',
          idOrdenTrabajo: '170001',
          ordenTrabajo: 'OT0000170001',
          estadoOT: 'C',
          accion: '001',
        ),
      ],
      parametros: [
        for (final p in params)
          ControlParametro(
            secuencial: p.$1,
            item: '13139',
            parametro: p.$2,
            tipo: p.$3,
            sucursal: '001',
            ordenTrabajo: 'OT0000170001',
            cal: '001',
          ),
      ],
      dispositivo: const ControlDispositivo(
        idCliente: '700001',
        identificacion: '0900000001',
        cliente: 'CLIENTE DE PRUEBA',
        codigoVehiculo: '1000001',
        vehiculo: 'PLC.:ABC-1234 MOT.:MOT123 CHA.:CHA123 MAR.:KIA TIP.:SEDAN '
            'MOD.:RIO COL.:BLANCO',
        producto: 'AUTOMEKANO BY HUNTER',
        tipoTrabajo: 'AME',
        trabajo: 'AM',
        serie: '860000000000001',
        idModelo: '368',
        modelo: 'GV-310 LAU',
        idMarca: '11',
        marca: 'QUECLINK',
        vid: '860000000000001',
      ),
    ));
  }

  @override
  Future<void> enviarFotoControl({
    required String orden,
    required String ordenServicio,
    required int secuencial,
    required String base64,
    String comentario = '',
  }) => _reply(null);

  @override
  Future<String> guardarCabecera(Map<String, String> dto) =>
      _reply('Calificación guardada (demo, no se envió).');

  @override
  Future<String> ejecutarComando(Map<String, String> dto) =>
      _reply('Comando de demo: no se envió a ninguna unidad.');

  /// Sin API no hay auditoría.
  @override
  Future<void> actualizarOrden(
    EventoOrden evento, {
    required String ordenId,
    required String orden,
  }) async {}

  @override
  Future<ControlSupervisorExtra> fetchControlSupervisor(ControlConsulta c) {
    const demo = ControlRespuesta(
      resumen: 'demo, sin API',
      texto: '',
      conDatos: false,
    );
    return _reply(const ControlSupervisorExtra(
      vehiculo: demo,
      combo: demo,
      fotos: demo,
      comandosRespuesta: demo,
      comandos: [],
    ));
  }
}
