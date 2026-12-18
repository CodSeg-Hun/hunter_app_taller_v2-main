import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_dates.dart';
import '../../core/ubicacion.dart';
import '../../models/workshop_models.dart';
import '../../repositories/api_client.dart';
import '../../repositories/app_repositories.dart';
import '../../repositories/chequeo_mapper.dart';
import '../../repositories/taller_repository.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/filter_panel.dart';
import '../../widgets/json_preview_dialog.dart';
import '../../widgets/respuesta_dialog.dart';
import '../../widgets/responsive.dart';
import 'chequeo_form_screen.dart';
import 'chequeo_recepcion_screen.dart';

/// Sección Chequeo de Órdenes de Trabajo (index 2), con las sub-pestañas
/// Chequeos y Novedad.
class ChequeoScreen extends StatefulWidget {
  const ChequeoScreen({super.key});

  @override
  State<ChequeoScreen> createState() => _ChequeoScreenState();
}

class _ChequeoScreenState extends State<ChequeoScreen> {
  int _tab = 0;

  /// Pestañas ya abiertas: se conservan (filtros, resultados) al cambiar de
  /// pestaña, como las secciones del MainShell; la Novedad no consulta el
  /// API hasta la primera visita.
  final _abiertas = {0};

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SubTabBar(
          labels: const ['Chequeos', 'Novedad'],
          activeIndex: _tab,
          onTap: (i) => setState(() {
            _tab = i;
            _abiertas.add(i);
          }),
        ),
        Expanded(
          child: IndexedStack(
            index: _tab,
            children: [
              const _ChequeoTab(),
              if (_abiertas.contains(1))
                const _NovedadTab()
              else
                const SizedBox.shrink(),
            ],
          ),
        ),
      ],
    );
  }
}

// ---- Pestaña CHEQUEO ----
class _ChequeoTab extends StatefulWidget {
  const _ChequeoTab();

  @override
  State<_ChequeoTab> createState() => _ChequeoTabState();
}

class _ChequeoTabState extends State<_ChequeoTab> {
  final _fechaIniCtrl =
      TextEditingController(text: AppDates.defaultDesdeStr);
  final _fechaFinCtrl =
      TextEditingController(text: AppDates.defaultHastaStr);
  final _osCtrl = TextEditingController();
  List<Technician> _tecnicos = const [];
  Technician? _tecnico; // null hasta cargar el combo
  List<WorkOrder> _resultados = const [];
  bool _cargando = true;
  String? _error;

  /// El supervisor elige técnico (o TODOS); el técnico solo ve las suyas.
  bool get _puedeElegir => Repositories.session?.esSupervisor ?? true;

  @override
  void initState() {
    super.initState();
    _iniciar();
  }

  @override
  void dispose() {
    _fechaIniCtrl.dispose();
    _fechaFinCtrl.dispose();
    _osCtrl.dispose();
    super.dispose();
  }

  /// Arma el filtro Técnico según el rol y busca con el propio usuario por
  /// defecto.
  Future<void> _iniciar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    final s = Repositories.session;
    try {
      final tecnicos = s == null || s.esSupervisor
          ? await Repositories.taller.fetchTecnicosChequeo()
          : [ChequeoMapper.propio(s)];
      if (!mounted) return;
      setState(() {
        _tecnicos = tecnicos;
        _tecnico = _tecnicoPorDefecto();
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _cargando = false;
      });
      return;
    }
    _buscar();
  }

  Technician? _tecnicoPorDefecto() => _tecnicos.isEmpty
      ? null
      : ChequeoMapper.tecnicoPorDefecto(
          _tecnicos, Repositories.session?.usuarioNet ?? '');

  /// Número de la última búsqueda pedida: una respuesta más vieja que llegue
  /// tarde se descarta (si no, pisaría el resultado de la más nueva).
  int _peticion = 0;

  Future<void> _buscar() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final peticion = ++_peticion;
    final tecnico = _tecnico;
    if (tecnico == null) {
      setState(() {
        _cargando = false;
        _error = 'No hay técnicos para tu usuario.';
      });
      return;
    }
    setState(() {
      _cargando = true;
      _error = null;
    });
    var r = const <WorkOrder>[];
    String? error;
    try {
      r = await Repositories.taller.fetchChequeos(
        tecnico: tecnico.code,
        os: _osCtrl.text,
        desde: parseFilterDate(_fechaIniCtrl.text),
        hasta: parseFilterDate(_fechaFinCtrl.text),
      );
    } on ApiException catch (e) {
      error = e.message;
    }
    if (!mounted || peticion != _peticion) return;
    setState(() {
      _resultados = r;
      _error = error;
      _cargando = false;
    });
  }

  void _clear() {
    FocusScope.of(context).unfocus();
    _osCtrl.clear();
    setState(() {
      _fechaIniCtrl.text = AppDates.defaultDesdeStr;
      _fechaFinCtrl.text = AppDates.defaultHastaStr;
      _tecnico = _tecnicoPorDefecto();
    });
    _buscar();
  }

  /// El chequeo es por O/Servicio: tocar una O/T abre el de toda su OS, con
  /// todas sus O/T de la lista.
  Future<void> _trabajar(WorkOrder w) async {
    final ots = _grupos[w.os] ?? [w];
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Mensaje de confirmación'),
        content: Text(
          'Desea Trabajar la Orden Trabajo: '
          '${ots.map((o) => o.ot).join(', ')}\n'
          'Cliente: ${w.identificacion} - ${w.cliente}\n'
          'Orden de Servicio: ${w.os}',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Aceptar')),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    // Misma consulta del listado (filtros de ahora), solo de esta OS: al
    // grabar se toma el técnico actual de cada O/T.
    final tecnico = _tecnico?.code ?? '';
    final desde = parseFilterDate(_fechaIniCtrl.text);
    final hasta = parseFilterDate(_fechaFinCtrl.text);
    Future<List<WorkOrder>> recargarOts() => Repositories.taller.fetchChequeos(
          tecnico: tecnico,
          os: w.os,
          desde: desde,
          hasta: hasta,
        );
    // Como Android: O/S recepcionada → recepción con el acta en PDF; sin
    // recepción → directo al formulario de chequeo.
    final chequeada = await Navigator.push<ResultadoChequeo>(
      context,
      MaterialPageRoute(
          builder: (_) => w.recepcionado
              ? ChequeoRecepcionScreen(
                  workOrder: w, ordenes: ots, recargarOts: recargarOts)
              : ChequeoFormScreen(
                  workOrder: w,
                  conNovedad: false,
                  ordenes: ots,
                  recargarOts: recargarOts)),
    );
    if (chequeada == null || !mounted) return;
    // Solo FINALIZADO saca la O/T de la consulta: es el único que se verifica.
    // Con otro estado la O/T sigue listada; se muestra lo que dijo el servidor.
    final grabadas = chequeada.ots.isEmpty ? [w.ot] : chequeada.ots;
    if (chequeada.finalizado) {
      await _verificarChequeo(grabadas);
    } else {
      await _mostrarRespuesta(grabadas, chequeada);
    }
  }

  /// Chequeo grabado con un estado distinto a FINALIZADO: alerta con el
  /// mensaje del servidor y búsqueda limpia.
  Future<void> _mostrarRespuesta(List<String> ots, ResultadoChequeo r) async {
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: AppColors.accent),
            SizedBox(width: 8),
            Expanded(child: Text('Chequeo grabado')),
          ],
        ),
        content: Text(
            'O/Trabajo ${ots.join(', ')} · estado ${r.estado}\n\n${r.mensaje}'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Aceptar')),
        ],
      ),
    );
    if (mounted) _clear();
  }

  /// Tras grabar, repite la MISMA consulta: si las O/T ya no aparecen, se
  /// chequearon; si alguna sigue, no. Con éxito la búsqueda se limpia para la
  /// siguiente OS; si no, queda a la vista para reintentar.
  Future<void> _verificarChequeo(List<String> ots) async {
    await _buscar();
    if (!mounted) return;
    final siguen = [
      for (final r in _resultados)
        if (ots.contains(r.ot)) r.ot,
    ];
    final sigue = siguen.isNotEmpty;
    final ok = _error == null && !sigue;
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(ok ? Icons.check_circle : Icons.error,
                color: ok ? AppColors.accent : AppColors.editable),
            const SizedBox(width: 8),
            Expanded(
                child: Text(ok
                    ? 'Chequeo registrado'
                    : 'No se chequeó correctamente')),
          ],
        ),
        content: Text(_error != null
            ? 'No se pudo volver a consultar para verificar la O/Trabajo '
                '${ots.join(', ')}: $_error'
            : sigue
                ? 'La O/Trabajo ${siguen.join(', ')} sigue apareciendo en la '
                    'consulta: el chequeo no quedó registrado. Ábrela y vuelve '
                    'a intentar.'
                : 'La O/Trabajo ${ots.join(', ')} ya no aparece en la '
                    'consulta: se chequeó correctamente.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Aceptar')),
        ],
      ),
    );
    if (ok && mounted) _clear(); // búsqueda limpia para la siguiente O/T
  }

  @override
  Widget build(BuildContext context) {
    final tecnico = _tecnico;
    return Column(
      children: [
        FilterPanel(
          onSearch: _buscar,
          onClear: _clear,
          activeChips: [
            if (tecnico != null) tecnico.name,
            if (_osCtrl.text.trim().isNotEmpty) 'OS: ${_osCtrl.text.trim()}',
          ],
          fields: [
            FilterDateField(
                label: 'Fecha Inicio',
                controller: _fechaIniCtrl,
                lastDate: AppDates.hoy,
                onChanged: (d) {
                  _fechaFinCtrl.text = AppDates.fmt(d);
                  _buscar();
                }),
            FilterDateField(
                label: 'Fecha Final',
                controller: _fechaFinCtrl,
                enabled: false),
            if (tecnico != null)
              FilterDropdown<Technician>(
                label: 'Técnico',
                value: tecnico,
                items: _tecnicos,
                itemLabel: (t) => t.name,
                onChanged: _puedeElegir
                    ? (v) => setState(() => _tecnico = v!)
                    : null,
              ),
            FilterField(
                label: 'Orden Servicio',
                controller: _osCtrl,
                hint: 'Orden Servicio',
                numeric: true,
                maxLength: 12,
                onSubmit: _buscar),
          ],
        ),
        Expanded(
          child: _cargando
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? _ErrorReintentar(
                  _error!,
                  onRetry: _tecnicos.isEmpty ? _iniciar : _buscar,
                )
              : _grupos.isEmpty
              ? const Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: Text('No hay O/Servicio para el criterio.',
                        style: TextStyle(color: Colors.black54)),
                  ),
                )
              : ListView(
                  children: [
                    AutoGrid(
                      children: [
                        for (final os in _grupos.keys)
                          _osGroupCard(os, _grupos[os]!),
                      ],
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  /// Agrupa las O/Trabajo resultantes por O/Servicio (conserva el orden).
  Map<String, List<WorkOrder>> get _grupos {
    final map = <String, List<WorkOrder>>{};
    for (final w in _resultados) {
      map.putIfAbsent(w.os, () => []).add(w);
    }
    return map;
  }

  /// Tarjeta de una O/Servicio con sus O/Trabajo listadas; se elige cuál
  /// chequear tocándola.
  Widget _osGroupCard(String os, List<WorkOrder> ots) {
    final primera = ots.first;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            color: AppColors.sectionBg,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('O/Servicio $os',
                          style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: AppColors.primary,
                              fontSize: 13)),
                    ),
                    StatusPill('${ots.length} O/Trabajo', kind: PillKind.info),
                  ],
                ),
                const SizedBox(height: 3),
                Text('${primera.identificacion} - ${primera.cliente}',
                    style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textStrong,
                        fontWeight: FontWeight.w600)),
                Text(primera.vehiculo,
                    style: const TextStyle(fontSize: 11, height: 1.3)),
              ],
            ),
          ),
          for (var i = 0; i < ots.length; i++) ...[
            if (i > 0) const Divider(height: 1),
            InkWell(
              onTap: () => _trabajar(ots[i]),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 18,
                      backgroundColor: AppColors.primarySoft,
                      child:
                          Icon(Icons.build, color: AppColors.primary, size: 18),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(ots[i].ot,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.steel,
                                  fontSize: 12.5)),
                          const SizedBox(height: 2),
                          Text('Tipo Trabajo: ${ots[i].tipoTrabajo}',
                              style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.label,
                                  fontWeight: FontWeight.w600)),
                          const SizedBox(height: 2),
                          Text(ots[i].productos,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right, color: Colors.black38),
                  ],
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

// ---- Pestaña NOVEDAD ----
class _NovedadTab extends StatefulWidget {
  const _NovedadTab();

  @override
  State<_NovedadTab> createState() => _NovedadTabState();
}

class _NovedadTabState extends State<_NovedadTab> {
  // Fecha única = un solo día (novedades de esa fecha).
  final _fechaCtrl =
      TextEditingController(text: AppDates.defaultDesdeStr);
  final _osCtrl = TextEditingController();
  List<Taller> _talleres = const [];
  Taller? _taller; // null hasta cargar el combo
  List<Novedad> _novedades = const [];
  final Map<String, String> _novedadPorOt = {}; // código elegido por O/T

  /// Sube en cada búsqueda: las tarjetas llevan esta revisión en su clave
  /// para que el combo y la observación se reinicien con la lista nueva (si
  /// no, mostrarían lo anterior y se enviaría vacío).
  int _revision = 0;
  List<WorkOrder> _resultados = const [];
  bool _cargando = true;
  String? _error;

  /// Se pulsó Buscar: Novedad solo consulta cuando el usuario lo pide.
  bool _busco = false;

  @override
  void initState() {
    super.initState();
    _iniciar();
  }

  @override
  void dispose() {
    _fechaCtrl.dispose();
    _osCtrl.dispose();
    super.dispose();
  }

  /// Carga los combos Taller y Novedad con el taller del login. No busca: la
  /// consulta la lanza el usuario con Buscar.
  Future<void> _iniciar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final r = await Future.wait([
        Repositories.taller.fetchTalleresAsignacion(),
        Repositories.taller.fetchNovedadesChequeo(),
      ]);
      if (!mounted) return;
      setState(() {
        _talleres = r[0] as List<Taller>;
        _novedades = r[1] as List<Novedad>;
        _taller = _tallerPorDefecto();
        _cargando = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.message;
        _cargando = false;
      });
    }
  }

  Taller? _tallerPorDefecto() {
    if (_talleres.isEmpty) return null;
    final login = Repositories.session?.taller ?? '';
    return _talleres.firstWhere(
      (t) => t.codigo == login,
      orElse: () => _talleres.first,
    );
  }

  /// Número de la última búsqueda pedida (ver `_ChequeoTabState._peticion`).
  int _peticion = 0;

  Future<void> _buscar() async {
    FocusManager.instance.primaryFocus?.unfocus();
    final peticion = ++_peticion;
    final dia = parseFilterDate(_fechaCtrl.text);
    setState(() {
      _busco = true;
      _cargando = true;
      _error = null;
    });
    var r = const <WorkOrder>[];
    String? error;
    try {
      // Igual que la app Android: ConsultaSupervisor con opción 7.
      r = await Repositories.taller.fetchAsignacion(
        os: _osCtrl.text,
        taller: _taller?.codigo ?? '',
        desde: dia,
        hasta: dia,
      );
    } on ApiException catch (e) {
      error = e.message;
    }
    if (!mounted || peticion != _peticion) return;
    setState(() {
      _resultados = r;
      _novedadPorOt.clear();
      _revision++;
      _error = error;
      _cargando = false;
    });
  }

  /// Filtros por defecto y lista vacía, sin buscar (la consulta la lanza el
  /// usuario). Una búsqueda en curso queda descartada.
  void _clear() {
    FocusScope.of(context).unfocus();
    _osCtrl.clear();
    _peticion++;
    setState(() {
      _fechaCtrl.text = AppDates.defaultDesdeStr;
      _taller = _tallerPorDefecto();
      _resultados = const [];
      _novedadPorOt.clear();
      _revision++;
      _busco = false;
      _cargando = false;
      _error = null;
    });
  }

  /// Código de la novedad de [w]: la elegida o, si no, la que trae la O/T.
  String? _novedadDe(WorkOrder w) =>
      _novedadPorOt[w.ot] ??
      _novedades.where((n) => n.descripcion == w.novedad).firstOrNull?.codigo;

  bool _grabando = false;

  /// Paso en curso para el aviso que bloquea la pantalla ("Leyendo
  /// ubicación…", "Grabando novedad…"); `null` = sin aviso (p. ej. mientras
  /// se ve la vista previa).
  String? _procesando;

  /// Grabar la novedad (`GET /GrabaIncidencia`): lee el GPS,
  /// muestra el JSON de la consulta, la envía con *Enviar* y muestra la
  /// respuesta del servidor.
  Future<void> _grabar(WorkOrder w) async {
    if (_grabando) return;
    final codigo = _novedadDe(w);
    final novedad =
        _novedades.where((n) => n.codigo == codigo).firstOrNull;
    if (novedad == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.editable,
          content: Text('Elige una novedad antes de grabar.'),
        ),
      );
      return;
    }
    setState(() {
      _grabando = true;
      _procesando = 'Leyendo ubicación…';
    });
    var lat = '';
    var lon = '';
    String? avisoGps;
    try {
      final c = await ubicacionActual();
      lat = c.latitud;
      lon = c.longitud;
    } on UbicacionException catch (e) {
      avisoGps = e.message;
    }
    if (!mounted) return;
    setState(() => _procesando = null);
    final s = Repositories.session;
    final query = ChequeoMapper.grabaIncidencia(
        novedad: novedad,
        observacion: w.observacionNovedad.trim(),
        w: w,
        usuarioNet: s?.usuarioNet ?? '',
        subsidiaria: s?.subsidiaria.codigo ?? '',
        latitud: lat,
        longitud: lon);
    final enviar = await JsonPreviewDialog.mostrar(
      context,
      JsonPreviewDialog(
        json: JsonPreviewDialog.formatear(query),
        subtitulo: 'GET /GrabaIncidencia (graba la novedad) · todavía no se ha '
            'enviado',
        aviso: avisoGps,
      ),
    );
    if (enviar != true || !mounted) {
      if (mounted) setState(() => _grabando = false);
      return;
    }
    setState(() => _procesando = 'Grabando novedad de ${w.ot}…');
    var ok = true;
    String texto;
    try {
      texto = await Repositories.taller.grabarIncidencia(query);
      unawaited(Repositories.taller.actualizarOrden(
        EventoOrden.chequeo,
        ordenId: w.idOrdenServicio,
        orden: w.os,
      ));
    } on ApiException catch (e) {
      ok = false;
      texto = RespuestaDialog.deError(e);
    }
    if (!mounted) return;
    setState(() {
      _grabando = false;
      _procesando = null;
    });
    await RespuestaDialog.mostrar(
      context,
      RespuestaDialog(
        metodo: 'GET /GrabaIncidencia · ${w.ot}',
        ok: ok,
        texto: texto,
      ),
    );
    if (!mounted) return;
    // Indicador visible del resultado y, si se guardó, filtros limpios para
    // empezar otra novedad.
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: ok ? AppColors.accent : AppColors.editable,
        content: Row(
          children: [
            Icon(ok ? Icons.check_circle : Icons.error, color: Colors.white),
            const SizedBox(width: 8),
            Expanded(
              child: Text(ok
                  ? 'Novedad de ${w.ot} guardada.'
                  : 'No se guardó la novedad de ${w.ot}.'),
            ),
          ],
        ),
      ),
    );
    if (ok) _clear();
  }

  @override
  Widget build(BuildContext context) {
    final procesando = _procesando;
    return Stack(
      children: [
        _contenido(),
        if (procesando != null) AvisoProcesando(procesando),
      ],
    );
  }

  Widget _contenido() {
    final taller = _taller;
    return Column(
      children: [
        FilterPanel(
          onSearch: _buscar,
          onClear: _clear,
          activeChips: [
            if (taller != null && !taller.todos) taller.nombre,
            if (_osCtrl.text.trim().isNotEmpty) 'OS: ${_osCtrl.text.trim()}',
          ],
          fields: [
            FilterDateField(
                label: 'Fecha',
                controller: _fechaCtrl,
                lastDate: AppDates.hoy),
            if (taller != null)
              FilterDropdown<Taller>(
                label: 'Taller',
                value: taller,
                items: _talleres,
                itemLabel: (t) => t.nombre,
                onChanged: (v) => setState(() => _taller = v!),
              ),
            FilterField(
                label: 'Orden Servicio',
                controller: _osCtrl,
                numeric: true,
                maxLength: 12,
                onSubmit: _buscar),
          ],
        ),
        Expanded(
          child: _cargando
              ? const Center(child: CircularProgressIndicator())
              : _error != null
              ? _ErrorReintentar(
                  _error!,
                  onRetry: _talleres.isEmpty ? _iniciar : _buscar,
                )
              : _resultados.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(32),
                    child: Text(
                        _busco
                            ? 'No hay O/Trabajo para el criterio.'
                            : 'Elige los filtros y pulsa Buscar.',
                        style: const TextStyle(color: Colors.black54)),
                  ),
                )
              : ListView(
                  children: [
                    AutoGrid(
                      children: [
                        for (final w in _resultados) _novedadCard(w),
                      ],
                    ),
                  ],
                ),
        ),
      ],
    );
  }

  Widget _novedadCard(WorkOrder w) {
    return Card(
        key: ValueKey('${w.ot}·$_revision'),
        clipBehavior: Clip.antiAlias,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${w.os} · ${w.ot}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: AppColors.steel,
                      fontSize: 13)),
              const SizedBox(height: 4),
              _nov('Cliente', '${w.identificacion} - ${w.cliente}'),
              _nov('Productos', w.productos),
              _nov('Tipo Trabajo', w.tipoTrabajo),
              _nov('Técnico', w.tecnico.name),
              _nov('Concesionario', w.concesionario),
              _nov('Comentario', w.comentario),
              const SizedBox(height: 8),
              DropdownButtonFormField<String>(
                initialValue: _novedadDe(w),
                isExpanded: true,
                isDense: true,
                style: const TextStyle(fontSize: 12.5, color: Colors.black87),
                decoration: const InputDecoration(
                    labelText: 'Novedad',
                    filled: true,
                    fillColor: Colors.white),
                items: [
                  for (final n in _novedades)
                    DropdownMenuItem(value: n.codigo, child: Text(n.descripcion)),
                ],
                onChanged: (v) => setState(() => _novedadPorOt[w.ot] = v!),
              ),
              const SizedBox(height: 8),
              TextFormField(
                maxLines: 2,
                maxLength: 200,
                initialValue: w.observacionNovedad,
                onChanged: (v) => w.observacionNovedad = v,
                decoration: const InputDecoration(
                    labelText: 'Observación',
                    filled: true,
                    fillColor: Colors.white),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: _grabando ? null : () => _grabar(w),
                  icon: const Icon(Icons.save, size: 18),
                  label: Text(_grabando ? 'Grabando…' : 'Grabar'),
                ),
              ),
            ],
          ),
        ),
    );
  }

  Widget _nov(String k, String v) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: RichText(
        text: TextSpan(
          style: const TextStyle(fontSize: 11.5, color: Colors.black87),
          children: [
            TextSpan(
                text: '$k: ',
                style: const TextStyle(
                    color: AppColors.label, fontWeight: FontWeight.w600)),
            TextSpan(text: v),
          ],
        ),
      ),
    );
  }
}

/// Mensaje de error del API con botón *Reintentar*.
class _ErrorReintentar extends StatelessWidget {
  const _ErrorReintentar(this.mensaje, {required this.onRetry});

  final String mensaje;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(mensaje,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Colors.black54)),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ),
      ),
    );
  }
}
