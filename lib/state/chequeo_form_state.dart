import 'package:flutter/foundation.dart';

import '../core/ubicacion.dart';
import '../models/chequeo_detalle.dart';
import '../models/photo_item.dart';
import '../models/reception_models.dart';
import '../models/workshop_models.dart';
import '../repositories/api_client.dart';
import '../repositories/app_repositories.dart';
import '../repositories/chequeo_form_mapper.dart';
import '../repositories/chequeo_mapper.dart';

/// Lo que el técnico registra por cada O/Trabajo de la OS; cada una se graba
/// con su propio Grabatrabajos.
class ChequeoOt {
  ChequeoOt(this.workOrder);

  final WorkOrder workOrder;
  ItemCombo? estado;
  String comentario = '';

  /// Dispositivo asignado en la pestaña Dispositivo (switch "Datos
  /// Correctos"), con su estado y la Ubicación escrita.
  bool dispositivoAsignado = false;
  ItemCombo? dispositivoSel;
  ItemCombo? estadoDispositivo;
  String ubicacion = '';

  /// Ya grabada: si falla otra, al volver a Finalizar no se reenvía.
  bool grabada = false;
}

/// Estado del formulario de chequeo de una O/Servicio con sus O/Trabajo
/// (pestañas Vehículo, Cliente, Dispositivo, Órdenes, Servicios, Imagen y
/// Motivo).
class ChequeoFormState extends ChangeNotifier {
  /// [workOrder] es la O/Trabajo tocada en la lista; [ordenes], todas las de
  /// su OS en la lista del técnico.
  ChequeoFormState({
    required this.workOrder,
    required this.conNovedad,
    List<WorkOrder>? ordenes,
    Future<Coordenadas> Function()? leerUbicacion,
    this.recargarOts,
  }) : ots = [
         for (final w in _conLaTocada(workOrder, ordenes ?? const []))
           ChequeoOt(w),
       ],
       _leerUbicacion = leerUbicacion ?? ubicacionActual;

  /// La misma consulta del listado (filtros incluidos), para tomar el técnico
  /// asignado al momento de grabar.
  final Future<List<WorkOrder>> Function()? recargarOts;

  /// Antes de Grabatrabajos: vuelve a consultar las O/T y toma su técnico
  /// actual (se pudo reasignar con el chequeo abierto). Devuelve las O/T por
  /// grabar que siguen sin técnico: Netsuite responde 500 si `idtecnico` va
  /// vacío. Lanza `ApiException` si la consulta falla.
  Future<List<String>> refrescarTecnicos() async {
    final recargar = recargarOts;
    if (recargar != null) {
      final actuales = await recargar();
      for (final o in ots) {
        final a = actuales.where((x) => x.ot == o.workOrder.ot).firstOrNull;
        if (a != null) o.workOrder.tecnico = a.tecnico;
      }
    }
    return [
      for (final o in pendientes)
        if (o.workOrder.tecnico.code.isEmpty) o.workOrder.ot,
    ];
  }

  static List<WorkOrder> _conLaTocada(WorkOrder w, List<WorkOrder> ordenes) =>
      ordenes.any((o) => o.ot == w.ot) ? ordenes : [w, ...ordenes];

  final WorkOrder workOrder;
  final bool conNovedad;

  /// O/Trabajo de la OS que se chequean juntas.
  final List<ChequeoOt> ots;

  /// La O/T tocada en la lista (por defecto de los cambios sin O/T).
  ChequeoOt get _tocada =>
      ots.firstWhere((o) => o.workOrder.ot == workOrder.ot);

  /// La pantalla se cerró: las respuestas que lleguen después (ConsultaOrdenes
  /// tarda hasta 45 s, el GPS 15 s) ya no notifican a nadie.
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

  /// GPS del equipo (inyectable en pruebas).
  final Future<Coordenadas> Function() _leerUbicacion;

  // Datos del API; se llenan en [cargar].
  bool cargando = false;
  String? error;
  DetalleChequeo? _detalle;

  /// O/Servicio de `ConsultaOrdenes` (opción 1); mientras carga, la armada
  /// con los datos de la fila de la O/T.
  ServiceOrder get order =>
      _detalle?.orden ?? ChequeoMapper.ordenDesdeOt(workOrder);

  /// Fila de la opción 2 de la O/T [ot] (`null` mientras carga).
  TrabajoOrden? trabajoDe(String ot) =>
      _detalle?.trabajos.where((t) => t.ot == ot).firstOrNull ??
      (ot == workOrder.ot ? _detalle?.trabajo : null);

  // --- Pestaña Dispositivo: se elige la Orden (empieza en "Seleccione") y
  // de ella salen su dispositivo, sus datos y el switch que lo asigna.

  /// Dispositivos de la orden (opción 4).
  List<ItemCombo> get dispositivos => _detalle?.dispositivos ?? const [];

  /// O/T elegida en el combo Orden (`null` = "Seleccione") y su
  /// dispositivo, que solo se muestra.
  ChequeoOt? ordenDispositivo;
  ItemCombo? get dispositivoSel {
    final o = ordenDispositivo;
    return o == null ? null : dispositivoDeOt(o);
  }

  /// Datos del dispositivo de la O/T elegida (opción 5).
  DeviceInfo? _infoDispositivo;
  DeviceInfo get dispositivo => _infoDispositivo ?? _sinDispositivo;

  /// Tipo por el prefijo del dispositivo, como Android: LOJ 001, MON 002,
  /// SIM 003. Solo 001 y 002 consultan y muestran sus datos.
  String get tipoDispositivo =>
      ChequeoFormMapper.tipoPorPrefijo(dispositivoSel?.descripcion ?? '');
  bool get muestraDatosDispositivo =>
      tipoDispositivo == '001' || tipoDispositivo == '002';

  /// Estado visible/editable y Vid/Ip editables según el tipo del
  /// dispositivo y la primera acción conocida de TODAS las O/T de la orden,
  /// como Android `poblar_datos_dispositivo`.
  ReglaDispositivo get reglaDispositivo => ReglaDispositivo.de(
      _detalle?.acciones ?? const [], dispositivo.tipo);

  /// Editables de la pestaña (se llenan con los del API al elegir el
  /// dispositivo). Pendiente: Vid/Ip no van en Grabatrabajos.
  String ubicacion = '';
  String vid = '';
  String ip = '';
  ItemCombo? _estadoDispositivo;

  /// El switch "Datos Correctos" de Dispositivo está activo: la O/T elegida
  /// tiene asignado el dispositivo elegido.
  bool get dispositivoAsignado {
    final o = ordenDispositivo;
    return o != null &&
        o.dispositivoAsignado &&
        o.dispositivoSel?.codigo == dispositivoSel?.codigo;
  }

  /// Sube cada vez que los editables cambian de valor (datos del API u otra
  /// O/T): la pantalla la usa en la clave de los campos para mostrarlo.
  int revisionEditables = 0;

  /// Catálogos de estados con código (lo que espera Grabatrabajos).
  List<ItemCombo> get estadosDispositivo =>
      _detalle?.estadosDispositivo ?? const [];
  List<ItemCombo> get estadosOrden => _detalle?.estadosOrden ?? const [];

  /// Historial de `ConsultarIncidencias`.
  List<String> get incidencias => _detalle?.incidencias ?? const [];
  bool get incidenciasSinDetalle => _detalle?.incidenciasSinDetalle ?? false;

  /// Catálogo de la pestaña Motivo con código (lo que espera GrabaIncidencia):
  /// el mismo de Novedad (`ConsultasGeneralesNetsuite` opción 6).
  List<Novedad> catalogoMotivo = const [];

  /// Error del catálogo de Motivo (aparte de [error]: tiene su propio
  /// *Reintentar* para no recargar todo el formulario).
  String? errorCatalogo;

  Future<void> cargarCatalogoMotivo() async {
    errorCatalogo = null;
    notifyListeners();
    try {
      catalogoMotivo = await Repositories.taller.fetchNovedadesChequeo();
    } on ApiException catch (e) {
      errorCatalogo = 'No se cargaron los motivos: ${e.message}';
    }
    notifyListeners();
  }

  static const _sinDispositivo = DeviceInfo(
      dispositivo: '', serie: '', unidad: '', modelo: '', vid: '', ip: '',
      simCard: '', ubicacion: '', servidor: '', firmware: '', script: '',
      apn: '');

  /// Carga las pestañas desde el API (o los datos de ejemplo en modo demo).
  Future<void> cargar() async {
    cargando = true;
    error = null;
    notifyListeners();
    try {
      final d = await Repositories.taller.fetchDetalleChequeo(workOrder);
      _detalle = d;
      servicios
        ..clear()
        ..addAll(d.servicios);
      for (final o in ots) {
        o.estado = d.estadosOrden.firstOrNull;
      }
      // El combo Orden de Dispositivo vuelve a "Seleccione" (como Android).
      ordenDispositivo = null;
      _infoDispositivo = null;
      _copiarEditables();
    } on ApiException catch (e) {
      error = e.message;
    }
    // Aparte: si falla el catálogo de Motivo, el resto del formulario sigue.
    if (catalogoMotivo.isEmpty) await cargarCatalogoMotivo();
    cargando = false;
    notifyListeners();
  }

  /// Editables y estado del dispositivo mostrado: los asignados a la O/T
  /// elegida o, si no, los del API.
  void _copiarEditables() {
    final o = ordenDispositivo;
    if (o != null && dispositivoAsignado) {
      ubicacion = o.ubicacion;
      _estadoDispositivo = o.estadoDispositivo;
    } else {
      ubicacion = _infoDispositivo?.ubicacion ?? '';
      _estadoDispositivo = estadosDispositivo.firstOrNull;
    }
    vid = _infoDispositivo?.vid ?? '';
    ip = _infoDispositivo?.ip ?? '';
    revisionEditables++;
  }

  /// Dispositivo de la O/T según su fila de la opción 2, si está en la
  /// opción 4 (`null` = la O/T no tiene dispositivo).
  ItemCombo? dispositivoDeOt(ChequeoOt o) {
    final codigo = trabajoDe(o.workOrder.ot)?.dispositivo ?? '';
    if (codigo.isEmpty) return null;
    return dispositivos.where((d) => d.codigo == codigo).firstOrNull;
  }

  /// Combo Orden: solo las O/T que tienen dispositivo.
  List<ChequeoOt> get ordenesConDispositivo => [
        for (final o in ots)
          if (dispositivoDeOt(o) != null) o,
      ];

  /// Combo Orden (`null` = "Seleccione"): muestra el dispositivo de esa O/T
  /// y, si es LOJ o MON, consulta sus datos (opción 5); SIM u otro no
  /// muestra datos (como Android).
  Future<void> elegirOrdenDispositivo(String? ot) async {
    ordenDispositivo = ots.where((o) => o.workOrder.ot == ot).firstOrNull;
    _infoDispositivo = null;
    _copiarEditables();
    final d = dispositivoSel;
    if (d == null || !muestraDatosDispositivo) {
      notifyListeners();
      return;
    }
    cargando = true;
    error = null;
    notifyListeners();
    try {
      _infoDispositivo =
          await Repositories.taller.fetchDispositivoChequeo(workOrder, d);
    } on ApiException catch (e) {
      error = e.message;
    }
    _copiarEditables();
    cargando = false;
    notifyListeners();
  }

  /// Por qué no se puede activar el switch (`null` = se puede), con los
  /// mensajes de Android.
  String? get faltaParaAsignar {
    if (dispositivoSel == null) return 'Selecciona la orden.';
    if (muestraDatosDispositivo && dispositivo.noParametrizado) {
      return 'Dispositivo no parametrizado';
    }
    if (muestraDatosDispositivo && ubicacion.trim().isEmpty) {
      return 'Debe ingresar la ubicación.';
    }
    return null;
  }

  /// Switch activado y confirmado: el dispositivo, su estado y la Ubicación
  /// quedan en la O/T elegida (van en su Grabatrabajos).
  void asignarDispositivo() {
    final o = ordenDispositivo;
    if (o == null || faltaParaAsignar != null) return;
    // El catálogo trae ASIGNADO primero; si el técnico no tocó el Estado en
    // Ordenes, confirmar el dispositivo lo pasa a TRABAJANDO (pedido del
    // usuario). Si ya lo cambió a mano, se respeta su elección.
    if (o.estado == estadosOrden.firstOrNull) {
      final trabajando = estadosOrden
          .where((e) => e.descripcion.toUpperCase() == 'TRABAJANDO')
          .firstOrNull;
      if (trabajando != null) o.estado = trabajando;
    }
    o
      ..dispositivoAsignado = true
      ..dispositivoSel = dispositivoSel
      ..estadoDispositivo = _estadoDispositivo
      ..ubicacion = ubicacion.trim();
    revisionEditables++;
    notifyListeners();
  }

  /// Switch desactivado: la O/T queda sin dispositivo asignado.
  void quitarDispositivo() {
    ordenDispositivo?.dispositivoAsignado = false;
    revisionEditables++;
    notifyListeners();
  }

  // Datos generales: ubicación del GPS ('' hasta leerla).
  String latitud = '';
  String longitud = '';
  bool leyendoUbicacion = false;
  String? errorUbicacion;

  /// Lee el GPS (al abrir y otra vez al finalizar). Si falla, deja la última
  /// ubicación leída y el motivo en [errorUbicacion].
  Future<void> leerUbicacion() async {
    leyendoUbicacion = true;
    notifyListeners();
    try {
      final c = await _leerUbicacion();
      latitud = c.latitud;
      longitud = c.longitud;
      errorUbicacion = null;
    } on UbicacionException catch (e) {
      errorUbicacion = e.message;
    }
    leyendoUbicacion = false;
    notifyListeners();
  }

  bool vehiculoDatosCorrectos = false;
  bool clienteDatosCorrectos = false;

  /// Estado del dispositivo mostrado en la pestaña Dispositivo (con su
  /// código, lo que espera Grabatrabajos).
  String get estadoDispositivo => _estadoDispositivo?.descripcion ?? '';

  // Servicios asociados (`ConsultaOrdenes` opción 3).
  final List<ServiceItem> servicios = [];

  final List<String> motivos = [];

  // Fotos capturadas (Datos Generales / Imagen)
  final List<PhotoItem> fotos = [];

  void setVehiculoCorrecto(bool v) {
    vehiculoDatosCorrectos = v;
    notifyListeners();
  }

  void setClienteCorrecto(bool v) {
    clienteDatosCorrectos = v;
    notifyListeners();
  }

  /// Por qué no se puede finalizar todavía (`null` = listo): sin los datos de
  /// la orden (vehículo y cliente de `ConsultaOrdenes`) no se graba.
  String? get faltaParaFinalizar {
    if (cargando) return 'Cargando los datos de la orden…';
    final o = _detalle?.orden;
    if (o == null) {
      return 'No se cargaron los datos de la orden. Pulsa Reintentar.';
    }
    final v = o.vehicle;
    if (v.placa.isEmpty && v.chasis.isEmpty && v.motor.isEmpty) {
      return 'No se cargaron los datos del vehículo. Pulsa Reintentar.';
    }
    if (o.client.name.isEmpty && o.client.ruc.isEmpty) {
      return 'No se cargaron los datos del cliente. Pulsa Reintentar.';
    }
    return null;
  }

  /// Vehículo y cliente deben confirmarse para grabar.
  bool get puedeGrabar => vehiculoDatosCorrectos && clienteDatosCorrectos;

  /// O/T con dispositivo en la opción 2 a las que aún no se les asignó en la
  /// pestaña Dispositivo (el switch es obligatorio para finalizar).
  List<String> get otsSinDispositivo => [
        for (final o in ots)
          if (_requiereDispositivo(o) && !o.dispositivoAsignado)
            o.workOrder.ot,
      ];

  bool _requiereDispositivo(ChequeoOt o) => dispositivoDeOt(o) != null;

  /// O/T que falta grabar con Grabatrabajos.
  List<ChequeoOt> get pendientes => [
        for (final o in ots)
          if (!o.grabada) o,
      ];

  /// [descripcion] es la del combo; se guarda el ítem con su código.
  /// Con el dispositivo ya asignado, el cambio también queda en su O/T.
  void setEstadoDispositivo(String descripcion) {
    _estadoDispositivo = estadosDispositivo
        .where((e) => e.descripcion == descripcion)
        .firstOrNull;
    if (dispositivoAsignado) {
      ordenDispositivo!.estadoDispositivo = _estadoDispositivo;
    }
    notifyListeners();
  }

  /// [ot] por defecto la tocada; la pestaña Ordenes pasa la de cada bloque.
  void setEstadoOrden(String descripcion, [ChequeoOt? ot]) {
    (ot ?? _tocada).estado =
        estadosOrden.where((e) => e.descripcion == descripcion).firstOrNull;
    notifyListeners();
  }

  void toggleServicio(ServiceItem s, bool v) {
    s.selected = v;
    notifyListeners();
  }

  void addMotivo(String m) {
    if (m == 'Ninguna' || motivos.contains(m)) return;
    motivos.add(m);
    notifyListeners();
  }

  void removeMotivo(String m) {
    motivos.remove(m);
    notifyListeners();
  }

  void setComentarioOrden(String v, [ChequeoOt? ot]) {
    (ot ?? _tocada).comentario = v;
    notifyListeners(); // el comentario cuenta en el % de avance
  }

  void notify() => notifyListeners();

  /// Cuerpo de `POST /Grabatrabajos` de [ot] (por defecto la tocada). Lo
  /// que aún no se sabe de dónde sale va vacío (ver
  /// [ChequeoFormMapper.grabaTrabajos]); sin comentario escrito va
  /// [sinComentario]. Sin dispositivo asignado va el de su fila de la
  /// opción 2, sin estado ni Ubicación.
  Map<String, String> dto([ChequeoOt? ot]) {
    final o = ot ?? _tocada;
    final s = Repositories.session;
    final comentario = o.comentario.trim();
    final asignado = o.dispositivoAsignado;
    return ChequeoFormMapper.grabaTrabajos(
        usuario: s?.usuarioId ?? '',
        supervisor: ChequeoFormMapper.supervisorNetsuite(s),
        // Solo el técnico asignado a la O/T; sin técnico va vacío: el
        // UsuarioNet de quien graba puede ser el supervisor y Netsuite lo
        // rechaza en custrecord_ht_ot_tecnicoasignacion.
        tecnico: o.workOrder.tecnico.code,
        ubicacion: asignado ? o.ubicacion : '',
        subsidiaria: s?.subsidiaria.codigo ?? '',
        idOrdenServicio: o.workOrder.idOrdenServicio,
        idOrdenTrabajo: o.workOrder.idOrdenTrabajo,
        ordenTrabajo: o.workOrder.ot,
        serie: asignado
            ? o.dispositivoSel?.codigo ?? ''
            : trabajoDe(o.workOrder.ot)?.dispositivo ?? '',
        estadoDispositivo: asignado ? o.estadoDispositivo?.codigo ?? '' : '',
        estadoTrabajo: o.estado?.codigo ?? '',
        comentario: comentario.isNotEmpty ? comentario : sinComentario,
        latitud: latitud,
        longitud: longitud);
  }

  /// Comentario que se envía cuando el usuario no escribe ninguno.
  static const sinComentario = 'Sin comentario';

  /// Fotos tomadas que aún no se subieron (Finalizar avisa antes de grabar).
  int get fotosSinSubir => fotos.where((f) => !f.enviada).length;

  /// Porcentaje de avance mostrado junto al panel de Motivos.
  /// Cuenta 3 puntos de la OS (vehículo, cliente, fotos subidas), 2 por cada
  /// O/T (comentario, estado FINALIZADO/INSTALADO) y 1 por cada O/T que
  /// requiere dispositivo (asignado).
  int get avance {
    var done = 0;
    var total = 3 + 2 * ots.length;
    if (vehiculoDatosCorrectos) done++;
    if (clienteDatosCorrectos) done++;
    if (fotos.any((f) => f.enviada)) done++; // cuenta solo si se subió
    for (final o in ots) {
      final estado = o.estado?.descripcion ?? '';
      if (o.comentario.trim().isNotEmpty) done++;
      if (estado == 'FINALIZADO' || estado == 'INSTALADO') done++;
      if (_requiereDispositivo(o)) {
        total++;
        if (o.dispositivoAsignado) done++;
      }
    }
    return ((done / total) * 100).round();
  }
}
