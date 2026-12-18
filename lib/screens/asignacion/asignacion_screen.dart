import 'package:flutter/material.dart';

import '../../core/app_dates.dart';
import '../../models/workshop_models.dart';
import '../../repositories/app_repositories.dart';
import '../../repositories/asignacion_mapper.dart';
import '../../state/asignacion_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/filter_panel.dart';
import '../../widgets/json_preview_dialog.dart';
import '../../widgets/respuesta_dialog.dart';
import '../../widgets/responsive.dart';

/// Asignación de Técnico: consulta O/Servicio por filtros y asigna el técnico
/// a una, varias o todas sus O/Trabajo.
class AsignacionScreen extends StatefulWidget {
  const AsignacionScreen({super.key});

  @override
  State<AsignacionScreen> createState() => _AsignacionScreenState();
}

class _AsignacionScreenState extends State<AsignacionScreen> {
  final _state = AsignacionState();
  final _osCtrl = TextEditingController();
  final _fechaIniCtrl =
      TextEditingController(text: AppDates.defaultDesdeStr);
  final _fechaFinCtrl =
      TextEditingController(text: AppDates.defaultHastaStr);
  Taller? _taller; // null hasta cargar los combos
  bool _soloRecepcionada = false;

  @override
  void initState() {
    super.initState();
    _iniciar();
  }

  /// Carga los combos con el taller del login por defecto. No busca al abrir:
  /// la búsqueda automática terminaba en "El servidor no respondió".
  Future<void> _iniciar() async {
    await _state.cargarCatalogos();
    if (!mounted || !_state.catalogosCargados) return;
    setState(() => _taller = _tallerPorDefecto());
  }

  Taller _tallerPorDefecto() {
    final login = Repositories.session?.taller ?? '';
    return _state.talleres.firstWhere(
      (t) => t.codigo == login,
      orElse: () => _state.talleres.first,
    );
  }

  @override
  void dispose() {
    _osCtrl.dispose();
    _fechaIniCtrl.dispose();
    _fechaFinCtrl.dispose();
    _state.dispose();
    super.dispose();
  }

  void _buscar() {
    FocusManager.instance.primaryFocus?.unfocus();
    _state.buscar(
      os: _osCtrl.text,
      taller: _taller?.codigo ?? '',
      soloRecepcionada: _soloRecepcionada,
      desde: parseFilterDate(_fechaIniCtrl.text),
      hasta: parseFilterDate(_fechaFinCtrl.text),
    );
  }

  /// Vuelve a los filtros por defecto y vacía la lista, sin buscar.
  void _clear() {
    FocusScope.of(context).unfocus();
    _osCtrl.clear();
    setState(() {
      _fechaIniCtrl.text = AppDates.defaultDesdeStr;
      _fechaFinCtrl.text = AppDates.defaultHastaStr;
      if (_state.catalogosCargados) _taller = _tallerPorDefecto();
      _soloRecepcionada = false;
    });
    _state.limpiar();
  }

  Future<void> _asignarUno(WorkOrder w) async {
    final t = await _pickTecnico();
    if (t == null) return;
    if (!await _confirmar('Asignación', _mensajeUno(w, t))) return;
    await _guardar([w], t, w.ot);
  }

  Future<void> _asignarATodas(String os, List<WorkOrder> ots) async {
    final r = await _dialogMasivo(
        'Asignar a todas', 'las ${ots.length} O/Trabajo de $os');
    if (r == null) return;
    await _guardar(ots, r.tecnico, 'todas las O/Trabajo de $os',
        fueraTaller: r.fueraTaller, fueraCiudad: r.fueraCiudad);
  }

  Future<void> _asignarASeleccionadas() async {
    final ots = _state.seleccionadas;
    final n = ots.length;
    final r =
        await _dialogMasivo('Asignar seleccionadas', '$n O/Trabajo seleccionada(s)');
    if (r == null) return;
    final enviado = await _guardar(ots, r.tecnico, '$n O/Trabajo seleccionada(s)',
        fueraTaller: r.fueraTaller, fueraCiudad: r.fueraCiudad);
    // Con Cancelar en la vista previa se conserva lo marcado.
    if (enviado) _state.clearSeleccion();
  }

  /// Envía la asignación y muestra el resultado. Devuelve `false` si no se
  /// envió (Cancelar en la vista previa o ya había un envío en curso).
  Future<bool> _guardar(List<WorkOrder> ots, Technician t, String scope,
      {bool? fueraTaller, bool? fueraCiudad}) async {
    if (_state.guardando) return false;
    if (!await _verJson(ots, t, fueraTaller, fueraCiudad)) return false;
    final r = await _state.guardar(ots, t,
        fueraTaller: fueraTaller, fueraCiudad: fueraCiudad);
    if (!mounted) return true;
    final ok = r.errores.isEmpty;
    await RespuestaDialog.mostrar(
      context,
      RespuestaDialog(
        metodo: 'POST /GuardartecnicoAsignadoSysHunter · '
            '${r.guardadas} de ${ots.length} O/Trabajo guardada(s)',
        ok: ok,
        texto: ok
            ? '${_resultadoMsg(t, scope)}\n\nRespuesta: '
                '${r.mensaje.isEmpty ? '(vacía)' : r.mensaje}'
            : r.errores.join('\n\n'),
      ),
    );
    if (!mounted) return true;
    // Vacía la lista: lo que se vea después sale de una búsqueda nueva.
    _clear();
    if (ok) {
      setState(() => _guardado = _resultadoMsg(t, scope));
      await Future<void>.delayed(duracionGuardado);
      if (mounted) setState(() => _guardado = null);
    }
    return true;
  }

  /// Texto del aviso "Asignación guardada"; `null` cuando no se muestra.
  String? _guardado;

  static const duracionGuardado = Duration(milliseconds: 1600);

  /// Vista previa del JSON: un cuerpo por O/Trabajo, armado igual que en el
  /// envío. `true` si el usuario pulsa Enviar.
  Future<bool> _verJson(List<WorkOrder> ots, Technician t, bool? fueraTaller,
      bool? fueraCiudad) async {
    final s = Repositories.session;
    final cuerpos = [
      for (final w in ots)
        AsignacionMapper.guardar(w,
            tecnico: t,
            fueraTaller: fueraTaller ?? w.fueraTaller,
            fueraCiudad: fueraCiudad ?? w.fueraCiudad,
            usuario: s?.usuarioNet ?? '',
            subsidiaria: s?.subsidiaria.codigo ?? ''),
    ];
    final enviar = await JsonPreviewDialog.mostrar(
      context,
      JsonPreviewDialog(
        json: JsonPreviewDialog.formatear(
            cuerpos.length == 1 ? cuerpos.single : cuerpos),
        subtitulo: 'POST /GuardartecnicoAsignadoSysHunter · '
            '${cuerpos.length == 1 ? '1 envío' : '${cuerpos.length} envíos, '
                'uno por O/Trabajo'} · todavía no se ha enviado',
      ),
    );
    return enviar == true && mounted;
  }

  /// Asignación masiva: técnico y Fuera Taller/Ciudad para todo el alcance.
  Future<({Technician tecnico, bool fueraTaller, bool fueraCiudad})?>
      _dialogMasivo(String titulo, String alcance) {
    Technician sel = Technician.sinAsignar;
    bool ft = false;
    bool fc = false;
    return showDialog<({Technician tecnico, bool fueraTaller, bool fueraCiudad})>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setLocal) {
          final asignado = sel.code.isNotEmpty;
          return AlertDialog(
            title: Text(titulo),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Se aplicará a $alcance.',
                    style: const TextStyle(fontSize: 13, color: Colors.black54)),
                const SizedBox(height: 12),
                DropdownButtonFormField<Technician>(
                  initialValue: sel,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Técnico'),
                  items: [
                    for (final t in _state.tecnicosConVacio)
                      DropdownMenuItem(value: t, child: Text(t.name)),
                  ],
                  onChanged: (t) => setLocal(() {
                    sel = t!;
                    if (sel.code.isEmpty) {
                      ft = false;
                      fc = false;
                    }
                  }),
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  dense: true,
                  value: ft,
                  title: const Text('Fuera Taller'),
                  onChanged:
                      asignado ? (v) => setLocal(() => ft = v ?? false) : null,
                ),
                CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  controlAffinity: ListTileControlAffinity.leading,
                  dense: true,
                  value: fc,
                  title: const Text('Fuera Ciudad'),
                  onChanged:
                      asignado ? (v) => setLocal(() => fc = v ?? false) : null,
                ),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cancelar')),
              ElevatedButton(
                onPressed: () => Navigator.pop(context,
                    (tecnico: sel, fueraTaller: ft, fueraCiudad: fc)),
                child: const Text('Grabar'),
              ),
            ],
          );
        },
      ),
    );
  }

  String _mensajeUno(WorkOrder w, Technician t) =>
      '¿Grabar la asignación de "${t.name}" a la O/Trabajo ${w.ot}?';

  String _resultadoMsg(Technician t, String scope) => t.code.isEmpty
      ? 'Se dejó sin asignar $scope.'
      : 'Técnico ${t.name} asignado a $scope.';

  /// Selector de técnico; "SIN ASIGNAR" permite quitar la asignación.
  Future<Technician?> _pickTecnico() {
    return showModalBottomSheet<Technician>(
      context: context,
      builder: (_) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            const Padding(
              padding: EdgeInsets.all(16),
              child: Text('Seleccionar técnico',
                  style: TextStyle(fontWeight: FontWeight.w700)),
            ),
            ListTile(
              leading: const Icon(Icons.person_off_outlined,
                  color: AppColors.editable),
              title: const Text('SIN ASIGNAR'),
              subtitle: const Text('Dejar / quitar la asignación'),
              onTap: () => Navigator.pop(context, Technician.sinAsignar),
            ),
            const Divider(height: 1),
            for (final t in _state.tecnicos)
              ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text(t.name),
                subtitle: Text(t.code),
                onTap: () => Navigator.pop(context, t),
              ),
          ],
        ),
      ),
    );
  }

  Future<bool> _confirmar(String titulo, String mensaje) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(titulo),
        content: Text(mensaje),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancelar')),
          ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Grabar')),
        ],
      ),
    );
    return ok ?? false;
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        _contenido(),
        // Bloquea la pantalla mientras graba y luego muestra el check.
        ListenableBuilder(
          listenable: _state,
          builder: (context, _) {
            final guardado = _guardado;
            if (_state.guardando) return _avisoGrabando();
            if (guardado != null) {
              return AvisoProcesando('Asignación guardada',
                  detalle: guardado, listo: true);
            }
            return const SizedBox.shrink();
          },
        ),
      ],
    );
  }

  /// La barra va siempre en movimiento: con una sola O/Trabajo quedaría quieta
  /// en 0 % y parecería trabada mientras el servidor responde.
  Widget _avisoGrabando() {
    final total = _state.totalGuardar;
    final hechas = _state.procesadas;
    final actual = hechas < total ? hechas + 1 : total;
    final reintento = _state.reintentos > 0
        ? ' · reintentando (${_state.reintentos})…'
        : '';
    return AvisoProcesando('Grabando asignación…',
        detalle: 'O/Trabajo $actual de $total$reintento');
  }

  Widget _contenido() {
    return Column(
      children: [
        _filtros(),
        Expanded(
          child: ListenableBuilder(
            listenable: _state,
            builder: (context, _) => _resultados(),
          ),
        ),
        // Barra de acción de la selección múltiple.
        ListenableBuilder(
          listenable: _state,
          builder: (context, _) {
            if (_state.seleccionadasCount == 0) return const SizedBox.shrink();
            return Material(
              elevation: 8,
              color: AppColors.surface,
              child: SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.all(10),
                  child: Row(
                    children: [
                      Text('${_state.seleccionadasCount} seleccionada(s)',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 13)),
                      const Spacer(),
                      TextButton(
                        onPressed: _state.clearSeleccion,
                        child: const Text('Quitar'),
                      ),
                      const SizedBox(width: 6),
                      ElevatedButton.icon(
                        onPressed:
                            _state.guardando ? null : _asignarASeleccionadas,
                        icon: const Icon(Icons.person_add_alt_1, size: 18),
                        label: Text(
                            _state.guardando ? 'Grabando…' : 'Asignar'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ],
    );
  }

  List<String> _chips() => [
        if (_taller case final t? when !t.todos) t.nombre,
        if (_osCtrl.text.trim().isNotEmpty) 'OS: ${_osCtrl.text.trim()}',
        if (_soloRecepcionada) 'O/S Recepcionada',
      ];

  Widget _filtros() {
    final taller = _taller;
    return FilterPanel(
      onSearch: _buscar,
      onClear: _clear,
      activeChips: _chips(),
      fields: [
        FilterDateField(
            label: 'Fecha Inicio',
            controller: _fechaIniCtrl,
            lastDate: AppDates.hoy,
            onChanged: (d) =>
                setState(() => _fechaFinCtrl.text = AppDates.fmt(d))),
        FilterDateField(
            label: 'Fecha Final',
            controller: _fechaFinCtrl,
            enabled: false),
        if (taller != null)
          FilterDropdown<Taller>(
            label: 'Taller',
            value: taller,
            items: _state.talleres,
            itemLabel: (t) => t.nombre,
            onChanged: (v) => setState(() => _taller = v!),
          ),
        FilterField(
          label: 'Orden Servicio',
          controller: _osCtrl,
          hint: 'OS…',
          numeric: true,
          maxLength: 12,
          onSubmit: _buscar,
        ),
      ],
      extra: Row(
        children: [
          Checkbox(
            value: _soloRecepcionada,
            onChanged: (v) => setState(() => _soloRecepcionada = v ?? false),
          ),
          const Text('O/S Recepcionada', style: TextStyle(fontSize: 13)),
        ],
      ),
    );
  }

  Widget _resultados() {
    if (_state.cargando) {
      return const Center(child: CircularProgressIndicator());
    }
    final error = _state.error;
    if (error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.black54)),
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _state.catalogosCargados ? _buscar : _iniciar,
                icon: const Icon(Icons.refresh),
                label: const Text('Reintentar'),
              ),
            ],
          ),
        ),
      );
    }
    final grupos = _state.porOrdenServicio;
    if (grupos.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
              _state.busco
                  ? 'No hay O/Trabajo para el criterio de búsqueda.'
                  : 'Elige los filtros y pulsa Buscar.',
              style: const TextStyle(color: Colors.black54)),
        ),
      );
    }
    return ListView(
      children: [
        AutoGrid(
          children: [
            for (final entry in grupos.entries)
              _grupoOs(entry.key, entry.value),
          ],
        ),
      ],
    );
  }

  Widget _grupoOs(String os, List<WorkOrder> ots) {
    final primera = ots.first;
    return Card(
        clipBehavior: Clip.antiAlias,
        child: Column(
          children: [
            Container(
              color: AppColors.sectionBg,
              padding: const EdgeInsets.fromLTRB(12, 8, 6, 8),
              child: Row(
                children: [
                  const Icon(Icons.receipt_long,
                      size: 16, color: AppColors.textMuted),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'O/Servicio $os',
                          style: const TextStyle(
                              color: AppColors.textStrong,
                              fontWeight: FontWeight.w700,
                              fontSize: 12.5),
                        ),
                        Text(
                          primera.cliente,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: AppColors.textMuted, fontSize: 11),
                        ),
                        Text(
                          'Cédula/RUC: ${primera.identificacion}',
                          style: const TextStyle(
                              color: AppColors.textMuted, fontSize: 11),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _asignarATodas(os, ots),
                    icon: const Icon(Icons.group_add, size: 16),
                    label: const Text('Todas'),
                  ),
                ],
              ),
            ),
            for (final w in ots) _otTile(w),
          ],
        ),
    );
  }

  Widget _otTile(WorkOrder w) {
    return Container(
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: Color(0xFFE0E0E0))),
      ),
      padding: const EdgeInsets.fromLTRB(8, 8, 12, 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Checkbox(
            value: _state.isSelected(w),
            onChanged: (v) => _state.toggleSeleccion(w, v ?? false),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('O/T: ${w.ot}',
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: AppColors.textStrong,
                            fontSize: 13)),
                    const Spacer(),
                    w.asignado
                        ? const StatusPill('Asignado', kind: PillKind.success)
                        : const StatusPill('Sin asignar',
                            kind: PillKind.danger),
                  ],
                ),
                const SizedBox(height: 4),
                Text(w.vehiculo,
                    style: const TextStyle(fontSize: 11.5, height: 1.35)),
                const SizedBox(height: 4),
                _kv('Productos', w.productos),
                _kv('Tipo Trabajo', w.tipoTrabajo),
                _kv('Concesionario', w.concesionario),
                _kv('Comentario', w.comentario),
                const SizedBox(height: 8),
                // Pide confirmación: nada cambia hasta Grabar.
                InkWell(
                  onTap: () => _asignarUno(w),
                  child: InputDecorator(
                    decoration: const InputDecoration(
                      labelText: 'Técnico',
                      suffixIcon: Icon(Icons.arrow_drop_down),
                      isDense: true,
                    ),
                    child: Text(
                      w.tecnico.name,
                      style: TextStyle(
                        fontSize: 13,
                        color: w.asignado
                            ? AppColors.textStrong
                            : AppColors.textMuted,
                      ),
                    ),
                  ),
                ),
                // Comentario Técnico oculto: el guardado no tiene campo
                // para enviarlo.
                // const SizedBox(height: 8),
                // TextFormField(
                //   key: ValueKey('comtec-${w.ot}'),
                //   initialValue: w.comTecnico,
                //   minLines: 1,
                //   maxLines: 2,
                //   maxLength: 200,
                //   style: const TextStyle(fontSize: 13),
                //   decoration: const InputDecoration(
                //     labelText: 'Comentario Técnico',
                //     isDense: true,
                //   ),
                //   onChanged: (v) => _state.setComTecnico(w, v),
                // ),
                const SizedBox(height: 4),
                Row(
                  children: [
                    _check('Fuera Taller', w.fueraTaller,
                        (v) => _state.setFueraTaller(w, v)),
                    _check('Fuera Ciudad', w.fueraCiudad,
                        (v) => _state.setFueraCiudad(w, v)),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _kv(String k, String v) {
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

  Widget _check(String label, bool value, ValueChanged<bool> onChanged) {
    return Expanded(
      child: Row(
        children: [
          Checkbox(
            value: value,
            onChanged: (v) => onChanged(v ?? false),
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
            visualDensity: VisualDensity.compact,
          ),
          Flexible(
            child: Text(label, style: const TextStyle(fontSize: 12)),
          ),
        ],
      ),
    );
  }
}
