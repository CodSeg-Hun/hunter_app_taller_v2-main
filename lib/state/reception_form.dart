import 'package:flutter/foundation.dart';

import '../models/photo_item.dart';
import '../models/reception_models.dart';
import '../repositories/api_client.dart';
import '../repositories/taller_repository.dart';

/// Estado de la recepción de un vehículo: se precarga con los datos de la
/// orden y permite editar los campos.
class ReceptionForm extends ChangeNotifier {
  ReceptionForm(this.order)
      : email = order.client.email,
        telefono = order.client.telefono,
        recibeCliente = order.client.name,
        entregaCliente = order.client.name,
        novedadComercial = order.consideracion;

  final ServiceOrder order;

  // Datos de la entrega del vehículo (editables).
  String email;
  String telefono;
  String recibeCliente;
  String entregaCliente;

  // Observaciones (todos opcionales).
  String odometro = '';
  String combustiblePct = '';
  String cantidadLlave = '';
  String cantidadControles = '';
  String fechaEntrega = '';
  String horaEntrega = '';
  String novedadesObservaciones = '';

  /// Precargada con `consideracion` de la O/Servicio.
  String novedadComercial;

  // Accesorios (de `TallerRepository.fetchAccesorios`).
  final List<Accessory> accesorios = [];
  bool cargandoAccesorios = false;
  String? errorAccesorios;
  String novedadesAccesorios = '';
  bool _cerrado = false;

  final List<PhotoItem> fotos = [];
  static const int minFotos = 3;

  /// Máximo de fotos por recepción: sus comentarios van en `novedadA`…
  /// `novedadJ` del DTO.
  static const int maxFotos = 10;

  /// Notifica cambios externos (p. ej. desde el componente de fotos).
  void notify() => notifyListeners();

  /// Carga (o reintenta cargar) los accesorios de la orden.
  Future<void> cargarAccesorios(TallerRepository repo) async {
    cargandoAccesorios = true;
    errorAccesorios = null;
    notifyListeners();
    List<Accessory> lista = const [];
    String? error;
    try {
      lista = await repo.fetchAccesorios(order);
    } on ApiException catch (e) {
      error = e.message;
    }
    if (_cerrado) return; // la pantalla se cerró antes de la respuesta
    accesorios
      ..clear()
      ..addAll(lista);
    errorAccesorios = error;
    cargandoAccesorios = false;
    notifyListeners();
  }

  @override
  void dispose() {
    _cerrado = true;
    super.dispose();
  }

  int get fotosRestantes =>
      (minFotos - fotos.length).clamp(0, minFotos).toInt();
  bool get cumpleMinimoFotos => fotos.length >= minFotos;

  void update(VoidCallback change) {
    change();
    notifyListeners();
  }

  void toggleAccessory(Accessory a, bool value) {
    a.selected = value;
    notifyListeners();
  }

  void setAllAccessories(bool value) {
    for (final a in accesorios) {
      a.selected = value;
    }
    notifyListeners();
  }

  int get accesoriosSeleccionados =>
      accesorios.where((a) => a.selected).length;
}
