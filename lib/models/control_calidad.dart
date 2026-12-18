// Control de Calidad. Los ejemplos de los campos son respuestas reales de
// `ConsultarDatosControlNetsuite` (RESTlet HU_EC_RS_PR_CALIDAD, OS1025141809).

/// O/Trabajo chequeada de la OS (opción 1).
class ControlOT {
  final String idOrdenServicio; // 3447728
  final String ordenServicio; // 1025141809 (sin "OS")
  final String fecha; // 29 JUNIO 2026
  final String grupoTrabajo; // AM
  final String item; // 13139
  final String descripcion; // VENT AUTOMEKANO BY HUNTER EQUIPO
  final String idUsuarioChequeo; // 2491
  final String usuarioChequeo; // E-2372 JOSUE FELIPE MACIAS LEON
  final String idOrdenTrabajo; // 172346
  final String ordenTrabajo; // OT0000172346
  final String estadoOT; // C
  final String accion; // 001

  const ControlOT({
    required this.idOrdenServicio,
    required this.ordenServicio,
    required this.fecha,
    required this.grupoTrabajo,
    required this.item,
    required this.descripcion,
    required this.idUsuarioChequeo,
    required this.usuarioChequeo,
    required this.idOrdenTrabajo,
    required this.ordenTrabajo,
    required this.estadoOT,
    required this.accion,
  });
}

/// Parámetro a calificar (opción 2). [cal] es mutable: vacío hasta que el
/// supervisor califica; "002" lo marca para `listadocalificar`.
class ControlParametro {
  final String secuencial; // 001
  final String item; // 13139
  final String parametro; // 001 - ADECUADO TIEMPO DE TRABAJO
  final String tipo; // TEC (técnico) / PRO (producto)
  final String sucursal; // 001
  final String ordenTrabajo;
  String cal;

  ControlParametro({
    required this.secuencial,
    required this.item,
    required this.parametro,
    required this.tipo,
    required this.sucursal,
    required this.ordenTrabajo,
    required this.cal,
  });

  bool get esTecnico => tipo.toUpperCase() == 'TEC';
}

/// Cliente, vehículo y dispositivo de la OS (opción 3); de aquí salen
/// `trabajo`, `idmarca` e `idmodelo` para ConsultarComando.
class ControlDispositivo {
  final String idCliente;
  final String identificacion;
  final String cliente;
  final String codigoVehiculo; // 1007276
  final String vehiculo; // PLC.:… MOT.:… CHA.:…
  final String producto; // AUTOMEKANO BY HUNTER
  final String tipoTrabajo; // AME
  final String trabajo; // AM
  final String serie;
  final String idModelo;
  final String modelo;
  final String idMarca;
  final String marca;
  final String vid;

  const ControlDispositivo({
    required this.idCliente,
    required this.identificacion,
    required this.cliente,
    required this.codigoVehiculo,
    required this.vehiculo,
    required this.producto,
    required this.tipoTrabajo,
    required this.trabajo,
    required this.serie,
    required this.idModelo,
    required this.modelo,
    required this.idMarca,
    required this.marca,
    required this.vid,
  });
}

/// Todo lo que se consulta de una OS para Calidad.
class ControlConsulta {
  final List<ControlOT> ordenes;
  final List<ControlParametro> parametros;
  final ControlDispositivo? dispositivo;

  const ControlConsulta({
    required this.ordenes,
    required this.parametros,
    required this.dispositivo,
  });

  bool get vacia => ordenes.isEmpty && parametros.isEmpty && dispositivo == null;
}

/// Comando del dispositivo (`ConsultarComando`), forma de la traza de
/// Android: `{vid, codigoProducto, codigoTipoDispositivo, codigoComando,
/// nombreComando, encendido, id, rowOrder}`.
class ControlComando {
  final String vid;
  final String codigoProducto; // CM
  final String codigoTipoDispositivo; // 120
  final String codigoComando; // 2
  final String nombreComando; // Bloquear encendido

  const ControlComando({
    required this.vid,
    required this.codigoProducto,
    required this.codigoTipoDispositivo,
    required this.codigoComando,
    required this.nombreComando,
  });
}

/// Respuesta cruda de una consulta del supervisor.
class ControlRespuesta {
  /// "HTTP 200 · {}", "HTTP 400 · …", etc.
  final String resumen;

  /// Cuerpo recibido (o detalle del error).
  final String texto;

  /// Trajo datos (no vacío ni error).
  final bool conDatos;

  const ControlRespuesta({
    required this.resumen,
    required this.texto,
    required this.conDatos,
  });
}

/// Parámetro del vehículo (`ConsultarDatosControl` opción 1, 3S):
/// `{codigo, descripcion, calificacion, tipoParametro, secuencial, …}`.
/// [calificacion] es mutable: "000" por defecto; con "002" entra en
/// `listadovehiculo`.
class ControlParamVehiculo {
  final String codigo; // 001
  final String descripcion; // 001 - ARMADO Y TAPIZADO
  final String tipoParametro; // VEH
  final String secuencial; // 001; puede llegar vacío
  String calificacion; // 000

  ControlParamVehiculo({
    required this.codigo,
    required this.descripcion,
    required this.tipoParametro,
    required this.secuencial,
    required this.calificacion,
  });
}

/// Opción del combo de calificación (`ConsultarDatosControl` opción 2):
/// 000 "", 001 BUENO, 002 MALO.
class ControlCalificacion {
  final String codigo;
  final String descripcion;

  const ControlCalificacion({required this.codigo, required this.descripcion});

  /// Solo el texto ("BUENO"), sin el código.
  String get etiqueta => descripcion.isEmpty ? codigo : descripcion;
}

/// Foto del técnico (`ConsultarDatosControl` opción 5): `imagen` en base64,
/// `origen` CDC, `orden_servicio` (id interno) y `tecnicoid`.
class ControlFoto {
  final String imagen;
  final String origen;
  final String ordenServicio;
  final String tecnicoId;

  const ControlFoto({
    required this.imagen,
    required this.origen,
    required this.ordenServicio,
    required this.tecnicoId,
  });
}

/// Consultas extra del supervisor, como Android: `ConsultarDatosControl`
/// opciones 1 (vehículo), 2 (combo) y 5 (fotos), y `ConsultarComando`.
/// Cada consulta guarda lo que respondió (para mostrarlo si no trae datos).
class ControlSupervisorExtra {
  final ControlRespuesta vehiculo;
  final ControlRespuesta combo;
  final ControlRespuesta fotos;
  final ControlRespuesta comandosRespuesta;
  final List<ControlComando> comandos;
  final List<ControlParamVehiculo> paramsVehiculo;
  final List<ControlCalificacion> calificaciones;
  final List<ControlFoto> fotosTecnico;

  const ControlSupervisorExtra({
    required this.vehiculo,
    required this.combo,
    required this.fotos,
    required this.comandosRespuesta,
    required this.comandos,
    this.paramsVehiculo = const [],
    this.calificaciones = const [],
    this.fotosTecnico = const [],
  });
}
