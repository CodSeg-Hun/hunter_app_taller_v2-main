import 'package:flutter/foundation.dart';

import '../models/photo_item.dart';

/// Avance de control de calidad de una O/Servicio en esta sesión.
class OrderQuality {
  final List<PhotoItem> fotosTecnico = [];
  bool tecnicoGuardado = false;
  bool? supervisorAprobado; // null = pendiente
}

/// Avance de control de calidad por O/Servicio.
class ControlCalidadState extends ChangeNotifier {
  static const int maxFotos = 10;

  final Map<String, OrderQuality> _byOs = {};

  OrderQuality forOrder(String os) =>
      _byOs.putIfAbsent(os, () => OrderQuality());

  void notify() => notifyListeners();

  void guardarTecnico(String os) {
    forOrder(os).tecnicoGuardado = true;
    notifyListeners();
  }

  void setAprobacion(String os, bool aprobado) {
    forOrder(os).supervisorAprobado = aprobado;
    notifyListeners();
  }
}
