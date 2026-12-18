import '../models/reception_models.dart';

/// Cuerpo de `POST /GenerarDocumentoPdf` (`GenerarPDF_DTO`): el backend arma
/// el acta en PDF de la orden y le adjunta la firma del cliente. La firma no
/// se guarda en el servidor por otra vía: solo viaja aquí.
class DocumentoPdf {
  DocumentoPdf._();

  /// `tipo`: acta de recepción y acta de entrega del vehículo.
  static const recepcion = 'RECEP';
  static const entrega = 'REVEH';

  /// [firma] es la del cliente en PNG base64 (`''` si no firmó). `orden` va
  /// con "OS" y `ordenNetsuite` es el id interno de la orden; sin sucursal
  /// (Salida no la trae) va "0".
  static Map<String, String> deOrden(
    ServiceOrder o, {
    required String tipo,
    required String usuario,
    required String subsidiaria,
    required String firma,
  }) => {
    'usuario': usuario,
    'cliente': o.client.ruc, // cédula
    'orden': o.os,
    'vehiculo': o.idVehiculo,
    'sucursal': o.sucursalId.isEmpty ? '0' : o.sucursalId,
    'firma': firma,
    'ordenNetsuite': o.idOrdenServicio,
    'vehiculoNetsuite': o.idVehiculo,
    'subsidiaria': subsidiaria,
    'tipo': tipo,
  };
}
