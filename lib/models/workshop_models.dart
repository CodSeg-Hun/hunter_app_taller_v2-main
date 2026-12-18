import 'reception_models.dart';

/// Técnico que puede ser asignado a una O/Trabajo.
class Technician {
  final String code;
  final String name;

  const Technician({required this.code, required this.name});

  /// Valor "sin asignar" usado por defecto en los dropdowns.
  static const Technician sinAsignar =
      Technician(code: '', name: 'SIN ASIGNAR');
}

/// Taller del filtro de Asignación. [todos] = "TODOS LOS TALLERES".
class Taller {
  final String codigo; // 10
  final String nombre; // GUAYAQUIL VERNAZA

  const Taller({required this.codigo, required this.nombre});

  static const String codigoTodos = '0';

  bool get todos => codigo == codigoTodos;
}

/// Ítem del catálogo de Novedades de Chequeo. El API repite
/// descripciones con códigos distintos ("Ninguna" 0 y 1): se identifica por
/// [codigo].
class Novedad {
  final String codigo; // 13
  final String descripcion; // No alcanzo el tiempo

  const Novedad({required this.codigo, required this.descripcion});
}

/// Estado de avance de una O/Servicio dentro del taller. El color se usa en el
/// grid de Salida de Vehículos para identificar rápidamente la fase.
enum OrderStage {
  recepcion('Recepción', 0xFFF1C40F),
  revision('Revisión', 0xFF2980B9),
  control('Control', 0xFF16A085),
  aprobacion('Aprobación', 0xFF8E44AD),
  salida('Salida', 0xFF7F8C8D);

  const OrderStage(this.label, this.colorValue);

  final String label;
  final int colorValue;
}

/// Orden de Trabajo (O/Trabajo) perteneciente a una O/Servicio. Una O/Servicio
/// puede tener varias O/Trabajo (p. ej. instalar dispositivo, mantenimiento…).
class WorkOrder {
  final String ot; // OT0000230970
  final String os; // OS al que pertenece (vincula con ServiceOrder)
  final String tipoTrabajo; // 001 - INST. DISPOSITIVO
  final String productos; // CAD - ALQU HM CORPORATIVO...
  final String concesionario;
  final String comentario;
  final String cliente;
  final String identificacion;
  final String vehiculo; // PLC.:… MOT.:… CHA.:… (resumen ya armado)

  // Ids de ConsultaSupervisor para guardar la asignación.
  final String idOrdenServicio;
  final String idOrdenTrabajo;
  final String idVehiculo;
  final String idCliente;
  final String grupo;
  final String familia; // familia del producto (el `grupo` del guardado)

  /// `recepcionado` de ConsultaData: con recepción se muestra el acta en PDF
  /// antes del chequeo; sin ella se va directo al chequeo.
  final bool recepcionado;
  final String idTaller;
  final String idTurno;

  // Estado mutable (se ajusta durante asignación / chequeo).
  String comTecnico;
  Technician tecnico;
  bool fueraTaller;
  bool fueraCiudad;
  String novedad; // catálogo de novedad seleccionada
  String observacionNovedad;

  WorkOrder({
    required this.ot,
    required this.os,
    required this.tipoTrabajo,
    required this.productos,
    required this.concesionario,
    this.comentario = 'Comentario',
    this.cliente = '',
    this.identificacion = '',
    this.vehiculo = '',
    this.idOrdenServicio = '',
    this.idOrdenTrabajo = '',
    this.idVehiculo = '',
    this.idCliente = '',
    this.grupo = '',
    this.familia = '',
    this.recepcionado = true,
    this.idTaller = '',
    this.idTurno = '',
    this.comTecnico = '',
    this.tecnico = Technician.sinAsignar,
    this.fueraTaller = false,
    this.fueraCiudad = false,
    this.novedad = 'Ninguna',
    this.observacionNovedad = '',
  });

  bool get asignado => tecnico.code.isNotEmpty;
}

/// Configuración del dispositivo/equipo que se instala en el bien.
class DeviceInfo {
  final String dispositivo; // MON - 4634238459
  final String serie;
  final String unidad; // CALAMP
  final String modelo; // LMU2630
  final String vid;
  final String ip;
  final String simCard;
  final String ubicacion;
  final String servidor;
  final String firmware;
  final String script;
  final String apn;

  /// `tipo` de la opción 5: "001" LoJack (Activación, Respuesta, Number
  /// Box, Ubicación editable) o "002" rastreo (Vid, Ip, Sim Card…).
  final String tipo;
  final String activacion; // 59F7617 (tipo 001)
  final String respuesta; // QQAS3 (tipo 001) / respuesta de la SIM (002)

  bool get esLoJack => tipo == '001';
  bool get esRastreo => tipo == '002';

  /// Android: ip o simcard "0" → "Dispositivo no parametrizado" (tipo 002).
  bool get noParametrizado => esRastreo && (ip == '0' || simCard == '0');

  const DeviceInfo({
    required this.dispositivo,
    required this.serie,
    required this.unidad,
    required this.modelo,
    required this.vid,
    required this.ip,
    required this.simCard,
    required this.ubicacion,
    required this.servidor,
    required this.firmware,
    required this.script,
    required this.apn,
    this.tipo = '',
    this.activacion = '',
    this.respuesta = '',
  });
}

/// Servicio asociado al dispositivo (BLOQUEAR ENCENDIDO, ABRIR SEGUROS…).
class ServiceItem {
  final String name;
  bool selected;
  final String? nota;

  ServiceItem(this.name, {this.selected = false, this.nota});

  /// Copia independiente (el estado se edita por orden/formulario).
  ServiceItem copy() => ServiceItem(name, selected: selected, nota: nota);
}

/// Parámetro de calidad a calificar (vehículo o producto).
class QualityParam {
  final String code; // 001
  final String name; // ARMADO Y TAPIZADO
  String calificacion; // '', BUENO, REGULAR, MALO...
  bool seleccionado;

  QualityParam({
    required this.code,
    required this.name,
    this.calificacion = '',
    this.seleccionado = false,
  });

  /// Copia independiente (la calificación se edita por orden).
  QualityParam copy() => QualityParam(
        code: code,
        name: name,
        calificacion: calificacion,
        seleccionado: seleccionado,
      );

  String get etiqueta => '$code - $name';
}

/// Fila del grid de Salida de Vehículos: O/Servicio + su fase actual.
/// [stage] es mutable: una orden en "Control" puede enviarse a "Salida".
class SalidaRow {
  final ServiceOrder order;
  final String taller;
  final String entregaCliente;
  OrderStage stage;

  /// Etapa tal como la envía ConsultaRecepcionGeneral (`TIPO`, p. ej.
  /// "REVISION TECNICA"); vacía en los datos de ejemplo.
  final String tipo;

  /// Detalle del vehículo de ConsultaRecepcionGeneral (`VEHI`); puede venir
  /// vacío.
  final String vehiculo;

  SalidaRow({
    required this.order,
    required this.taller,
    required this.entregaCliente,
    required this.stage,
    this.tipo = '',
    this.vehiculo = '',
  });
}

/// Contadores de Salida por etapa (ConsultaRecepcionGeneral opción 9).
class SalidaConteos {
  final Map<OrderStage, int> porEtapa;
  final int total;

  const SalidaConteos({required this.porEtapa, required this.total});

  /// Contadores calculados de las filas (datos de ejemplo).
  factory SalidaConteos.de(List<SalidaRow> rows) => SalidaConteos(
    porEtapa: {
      for (final s in OrderStage.values)
        s: rows.where((r) => r.stage == s).length,
    },
    total: rows.length,
  );
}
