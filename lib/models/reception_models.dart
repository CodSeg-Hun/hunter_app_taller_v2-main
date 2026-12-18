/// Cliente asociado a la orden de servicio.
class Client {
  final String name;
  final String ruc;
  final String direccion;
  final String telefono;
  final String email;

  const Client({
    required this.name,
    required this.ruc,
    required this.direccion,
    required this.telefono,
    required this.email,
  });
}

/// Datos del vehículo. [resumen] concatena la info como en el PDF.
class Vehicle {
  final String placa;
  final String motor;
  final String chasis;
  final String marca;
  final String tipo;
  final String modelo;
  final String color;
  final String comentario;
  final String cv; // C/V

  const Vehicle({
    required this.placa,
    required this.motor,
    required this.chasis,
    required this.marca,
    required this.tipo,
    required this.modelo,
    required this.color,
    required this.comentario,
    required this.cv,
  });

  String get resumen =>
      'PLC.:$placa MOT.:$motor CHA.:$chasis MAR.:$marca '
      'TIP:$tipo MOD.:$modelo COL.:$color';

  String get marcaModelo => '$marca / $modelo';
}

/// Orden de servicio: une cliente, vehículo y producto de la O/Venta.
class ServiceOrder {
  final String os; // OS1025175792
  final String producto; // CAD - ALQU HM CORPORATIVO EQUIPO ALQUILER
  final String lugarFecha; // Guayaquil, 3 MARZO 2026
  final DateTime fecha; // fecha de la O/Servicio (para filtros por rango)
  final Client client;
  final Vehicle vehicle;

  // Ids de ApiTaller (`ConsultaRecepcion`) para los siguientes pasos, como
  // guardar la recepción. Vacíos en los datos de ejemplo.
  final String idOrdenServicio;
  final String idOrdenTrabajo;
  final String ordenTrabajo; // OT0000172551
  final String estadoOT; // V - VENTAS
  final String idCliente;
  final String idVehiculo;
  final String idTaller;
  final String taller; // GUAYAQUIL VERNAZA
  final String tipoTrabajo;
  final String item; // VENT HUNTER RASTREO DISPOSITIVO
  final String anio;

  final String observacion;

  /// Novedad comercial de la O/Servicio (`consideracion`).
  final String consideracion;

  // Para guardar la recepción.
  final String empresaId; // 001
  final String sucursalId; // 5
  final String auditoria; // [TABLET].[20/10/2026].[14:04:57:853]

  const ServiceOrder({
    required this.os,
    required this.producto,
    required this.lugarFecha,
    required this.fecha,
    required this.client,
    required this.vehicle,
    this.idOrdenServicio = '',
    this.idOrdenTrabajo = '',
    this.ordenTrabajo = '',
    this.estadoOT = '',
    this.idCliente = '',
    this.idVehiculo = '',
    this.idTaller = '',
    this.taller = '',
    this.tipoTrabajo = '',
    this.item = '',
    this.anio = '',
    this.observacion = '',
    this.consideracion = '',
    this.empresaId = '',
    this.sucursalId = '',
    this.auditoria = '',
  });

  /// Número sin el prefijo "OS" para la búsqueda.
  String get osNumber => os.replaceAll(RegExp(r'[^0-9]'), '');

  /// True si la fecha de la O/Servicio está dentro del rango (inclusive).
  bool enRango(DateTime? desde, DateTime? hasta) {
    final d = DateTime(fecha.year, fecha.month, fecha.day);
    if (desde != null && d.isBefore(desde)) return false;
    if (hasta != null && d.isAfter(hasta)) return false;
    return true;
  }
}

/// Accesorio con el que cuenta el vehículo.
class Accessory {
  final String name;

  /// Código del accesorio en ApiTaller (`A1`, `A2`…), que se envía al guardar
  /// la recepción; vacío en los datos de ejemplo.
  final String codigo;
  bool selected;

  Accessory(this.name, {this.codigo = '', this.selected = false});
}
