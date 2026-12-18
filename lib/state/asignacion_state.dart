import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/workshop_models.dart';
import '../repositories/api_client.dart';
import '../repositories/app_repositories.dart';
import '../repositories/taller_repository.dart';

/// Estado de Asignación: resultados, selección múltiple de O/Trabajo y
/// guardado del técnico.
class AsignacionState extends ChangeNotifier {
  List<WorkOrder> _resultados = const [];
  final Set<String> _seleccionadas = {}; // por OT
  bool _busco = false;
  bool _cargando = false;
  String? _error;
  List<Taller> _talleres = const [];
  List<Technician> _tecnicos = const [];

  List<WorkOrder> get resultados => _resultados;
  bool get busco => _busco;
  bool get cargando => _cargando;

  /// Mensaje del último error del API (`null` si no hubo).
  String? get error => _error;

  /// Combos de la pantalla; vacíos hasta [cargarCatalogos].
  List<Taller> get talleres => _talleres;
  List<Technician> get tecnicos => _tecnicos;

  /// Técnicos con "SIN ASIGNAR" al inicio (para los selectores).
  List<Technician> get tecnicosConVacio => [Technician.sinAsignar, ..._tecnicos];

  bool get catalogosCargados => _talleres.isNotEmpty;

  /// La pantalla se cerró (p. ej. cerrar sesión con una búsqueda en curso):
  /// lo que llegue después ya no notifica.
  bool _cerrado = false;

  @override
  void notifyListeners() {
    if (!_cerrado) super.notifyListeners();
  }

  @override
  void dispose() {
    _cerrado = true;
    super.dispose();
  }

  /// Carga los combos Taller y Técnico del supervisor de la sesión.
  Future<void> cargarCatalogos() async {
    _cargando = true;
    _error = null;
    notifyListeners();
    try {
      final r = await Future.wait([
        Repositories.taller.fetchTalleresAsignacion(),
        Repositories.taller.fetchTecnicosAsignar(),
      ]);
      _talleres = r[0] as List<Taller>;
      _tecnicos = r[1] as List<Technician>;
    } on ApiException catch (e) {
      _error = e.message;
    }
    _cargando = false;
    notifyListeners();
  }

  /// Agrupa los resultados por O/Servicio conservando el orden.
  Map<String, List<WorkOrder>> get porOrdenServicio {
    final map = <String, List<WorkOrder>>{};
    for (final w in _resultados) {
      map.putIfAbsent(w.os, () => []).add(w);
    }
    return map;
  }

  bool isSelected(WorkOrder w) => _seleccionadas.contains(w.ot);

  void toggleSeleccion(WorkOrder w, bool value) {
    if (value) {
      _seleccionadas.add(w.ot);
    } else {
      _seleccionadas.remove(w.ot);
    }
    notifyListeners();
  }

  int get seleccionadasCount => _seleccionadas.length;

  Future<void> buscar({
    String os = '',
    String taller = '',
    bool soloRecepcionada = false,
    DateTime? desde,
    DateTime? hasta,
  }) async {
    final peticion = ++_peticion;
    _busco = true;
    _cargando = true;
    _error = null;
    _seleccionadas.clear();
    notifyListeners();
    var resultados = const <WorkOrder>[];
    String? error;
    try {
      resultados = await Repositories.taller.fetchAsignacion(
        os: os,
        taller: taller,
        soloRecepcionada: soloRecepcionada,
        desde: desde,
        hasta: hasta,
      );
    } on ApiException catch (e) {
      error = e.message;
    }
    // Una búsqueda más nueva ya está en curso: esta respuesta se descarta.
    if (peticion != _peticion) return;
    _resultados = resultados;
    _error = error;
    _cargando = false;
    notifyListeners();
  }

  /// Número de la última búsqueda pedida (ver [buscar]).
  int _peticion = 0;

  /// Lista vacía, como antes de buscar (Limpiar). Una búsqueda en curso
  /// queda descartada.
  void limpiar() {
    _peticion++;
    _resultados = const [];
    _seleccionadas.clear();
    _busco = false;
    _cargando = false;
    _error = null;
    notifyListeners();
  }

  bool _guardando = false;

  bool get guardando => _guardando;

  /// Avance del envío en curso: O/Trabajo respondidas de [totalGuardar].
  int procesadas = 0;
  int totalGuardar = 0;

  /// Reintentos de la O/Trabajo en curso tras un corte de conexión (0 = primer
  /// intento).
  int reintentos = 0;

  /// Si se corta la conexión, se reintenta hasta este tiempo desde el primer
  /// intento de cada O/Trabajo; reasignar el mismo técnico no duplica nada.
  /// Las pruebas lo acortan.
  static Duration esperaMaxima = const Duration(minutes: 3);
  static Duration pausaReintento = const Duration(seconds: 3);

  /// Guarda [t] con una llamada por O/Trabajo y lo aplica en pantalla solo a
  /// las que el servidor aceptó. [fueraTaller]/[fueraCiudad] `null` = los que
  /// ya tiene cada O/Trabajo.
  Future<({int guardadas, List<String> errores, String mensaje})> guardar(
      List<WorkOrder> ots, Technician t,
      {bool? fueraTaller, bool? fueraCiudad}) async {
    _guardando = true;
    procesadas = 0;
    totalGuardar = ots.length;
    notifyListeners();
    var guardadas = 0;
    var mensaje = '';
    final errores = <String>[];
    // Una auditoría por OS aunque se guarden varias de sus O/Trabajo.
    final auditadas = <String>{};
    for (final w in ots) {
      final asignado = t.code.isNotEmpty;
      final ft = asignado && (fueraTaller ?? w.fueraTaller);
      final fc = asignado && (fueraCiudad ?? w.fueraCiudad);
      try {
        mensaje = await _guardarConReintento(w, t, ft, fc);
        _aplicarTecnico(w, t, fueraTaller: ft, fueraCiudad: fc);
        guardadas++;
        if (auditadas.add(w.idOrdenServicio)) {
          unawaited(Repositories.taller.actualizarOrden(
            EventoOrden.asignacion,
            ordenId: w.idOrdenServicio,
            orden: w.os,
          ));
        }
      } on ApiException catch (e) {
        errores.add('${w.ot}: ${e.detalle}');
      }
      reintentos = 0;
      procesadas++;
      notifyListeners();
    }
    _guardando = false;
    notifyListeners();
    return (guardadas: guardadas, errores: errores, mensaje: mensaje);
  }

  /// Guarda una O/Trabajo; si se corta la conexión (no llegó respuesta),
  /// reintenta cada [pausaReintento] mientras no pase [esperaMaxima].
  Future<String> _guardarConReintento(
      WorkOrder w, Technician t, bool ft, bool fc) async {
    final limite = DateTime.now().add(esperaMaxima);
    while (true) {
      try {
        return await Repositories.taller.guardarAsignacion(w,
            tecnico: t, fueraTaller: ft, fueraCiudad: fc);
      } on ApiException catch (e) {
        if (!e.sinEnviar ||
            !DateTime.now().add(pausaReintento).isBefore(limite)) {
          rethrow;
        }
        await Future<void>.delayed(pausaReintento);
        reintentos++;
        notifyListeners();
      }
    }
  }

  /// SIN ASIGNAR reinicia Fuera Taller/Ciudad; si no, los fija cuando vienen
  /// en [fueraTaller]/[fueraCiudad].
  void _aplicarTecnico(WorkOrder w, Technician t,
      {bool? fueraTaller, bool? fueraCiudad}) {
    w.tecnico = t;
    if (t.code.isEmpty) {
      w.fueraTaller = false;
      w.fueraCiudad = false;
    } else {
      if (fueraTaller != null) w.fueraTaller = fueraTaller;
      if (fueraCiudad != null) w.fueraCiudad = fueraCiudad;
    }
  }

  void setComTecnico(WorkOrder w, String v) {
    w.comTecnico = v;
    // No notifica: el campo de texto gestiona su propio estado.
  }

  void clearSeleccion() {
    _seleccionadas.clear();
    notifyListeners();
  }

  void setFueraTaller(WorkOrder w, bool v) {
    w.fueraTaller = v;
    notifyListeners();
  }

  void setFueraCiudad(WorkOrder w, bool v) {
    w.fueraCiudad = v;
    notifyListeners();
  }

  List<WorkOrder> get seleccionadas =>
      _resultados.where((w) => _seleccionadas.contains(w.ot)).toList();
}
