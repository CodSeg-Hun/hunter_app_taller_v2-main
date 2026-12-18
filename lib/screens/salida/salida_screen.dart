import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/app_dates.dart';
import '../../models/workshop_models.dart';
import '../../repositories/api_client.dart';
import '../../repositories/app_repositories.dart';
import '../../repositories/documento_pdf.dart';
import '../../repositories/salida_mapper.dart';
import '../../repositories/taller_repository.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/filter_panel.dart';
import '../../widgets/json_preview_dialog.dart';
import '../../widgets/respuesta_dialog.dart';
import '../../widgets/responsive.dart';
import 'acta_entrega_screen.dart';

/// Sección Salida de Vehículos (index 4): autoriza la salida una vez concluidos
/// los controles. Grid por fecha coloreado por estado, con contadores
/// (ConsultaRecepcionGeneral: opción 8 la lista y 9 los contadores).
class SalidaScreen extends StatefulWidget {
  const SalidaScreen({super.key});

  @override
  State<SalidaScreen> createState() => _SalidaScreenState();
}

class _SalidaScreenState extends State<SalidaScreen> {
  final _fechaIniCtrl =
      TextEditingController(text: AppDates.defaultDesdeStr);
  final _fechaFinCtrl =
      TextEditingController(text: AppDates.defaultHastaStr);
  List<SalidaRow> _rows = const [];
  SalidaConteos? _conteosApi;
  bool _cargando = false;
  bool _buscado = false;
  String? _error;

  /// O/Servicio cuya acta de salida se está generando.
  String? _generando;

  /// Filtro de estado tipo Option Button. null = Todos.
  OrderStage? _stageFilter;

  @override
  void dispose() {
    _fechaIniCtrl.dispose();
    _fechaFinCtrl.dispose();
    super.dispose();
  }

  /// Busca solo cuando el usuario pulsa Buscar, como Asignación y Chequeo.
  Future<void> _buscar() async {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _cargando = true;
      _buscado = true;
      _error = null;
    });
    final desde = parseFilterDate(_fechaIniCtrl.text);
    final hasta = parseFilterDate(_fechaFinCtrl.text);
    try {
      final r = await Future.wait<Object>([
        Repositories.taller.fetchSalidaRows(desde: desde, hasta: hasta),
        Repositories.taller.fetchSalidaConteos(desde: desde, hasta: hasta),
      ]);
      if (!mounted) return;
      setState(() {
        _rows = r[0] as List<SalidaRow>;
        _conteosApi = r[1] as SalidaConteos;
        _cargando = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _rows = const [];
        _conteosApi = null;
        _error = e.message;
        _cargando = false;
      });
    }
  }

  void _clear() {
    FocusScope.of(context).unfocus();
    setState(() {
      _fechaIniCtrl.text = AppDates.defaultDesdeStr;
      _fechaFinCtrl.text = AppDates.defaultHastaStr;
      _stageFilter = null;
      _rows = const [];
      _conteosApi = null;
      _buscado = false;
      _error = null;
    });
  }

  /// Contadores de la opción 9 (como Android); sin ellos, los de la lista.
  SalidaConteos get _conteos => _conteosApi ?? SalidaConteos.de(_rows);

  List<SalidaRow> get _visibles => _stageFilter == null
      ? _rows
      : _rows.where((r) => r.stage == _stageFilter).toList();

  @override
  Widget build(BuildContext context) {
    final filtro = FilterPanel(
      onSearch: _buscar,
      onClear: _clear,
      activeChips: [
        _fechaFinCtrl.text == _fechaIniCtrl.text
            ? _fechaIniCtrl.text
            : '${_fechaIniCtrl.text} – ${_fechaFinCtrl.text}',
        if (_stageFilter != null) _stageFilter!.label,
      ],
      fields: [
        FilterDateField(
            label: 'Fecha Inicio',
            controller: _fechaIniCtrl,
            lastDate: AppDates.hoy,
            // La Final queda en hoy aunque cambie la Inicio: se consulta de
            // la Inicio a hoy. Solo busca al pulsar Buscar.
            onChanged: (_) => setState(() {})),
        FilterDateField(
            label: 'Fecha Final',
            controller: _fechaFinCtrl,
            enabled: false),
      ],
    );
    // Option buttons de estado + total (filtran el grid).
    final estados = Container(
      width: double.infinity,
      color: AppColors.sectionBg,
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 8),
      child: _optionButtons(),
    );
    return LayoutBuilder(
      builder: (context, c) {
        // Poca altura (celular en horizontal): toda la pantalla se desplaza
        // para que el filtro abierto y los estados no desborden. En vertical,
        // la lista ocupa el resto.
        if (c.maxHeight < _altoMinimo) {
          return ListView(
            children: [filtro, estados, _contenido(desplazable: true)],
          );
        }
        return Column(
          children: [
            filtro,
            estados,
            Expanded(child: _contenido(desplazable: false)),
          ],
        );
      },
    );
  }

  /// Alto por debajo del cual la pantalla completa se desplaza.
  static const _altoMinimo = 480.0;

  /// Lista de vehículos o el mensaje (cargando, error, sin resultados).
  /// [desplazable]: va dentro del ListView de la pantalla (sin su propio
  /// scroll).
  Widget _contenido({required bool desplazable}) {
    final visibles = _visibles;
    if (_cargando) {
      return const Padding(
        padding: EdgeInsets.all(32),
        child: Center(child: CircularProgressIndicator()),
      );
    }
    if (_error != null || visibles.isEmpty) {
      final mensaje = Padding(
        padding: const EdgeInsets.all(32),
        child: Text(
            _error ??
                (_buscado
                    ? 'No hay vehículos en este estado.'
                    : 'Elige las fechas y pulsa Buscar.'),
            textAlign: TextAlign.center,
            style: TextStyle(
                color: _error != null ? AppColors.editable : Colors.black54)),
      );
      return desplazable
          ? mensaje
          : Center(child: SingleChildScrollView(child: mensaje));
    }
    final grid = AutoGrid(
      children: [
        for (final r in visibles) _salidaCard(r),
      ],
    );
    return desplazable ? grid : ListView(children: [grid]);
  }

  Widget _optionButtons() {
    final c = _conteos;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        _stageChip('Todos', null, c.total, AppColors.primary),
        for (final s in OrderStage.values)
          _stageChip(s.label, s, c.porEtapa[s] ?? 0, Color(s.colorValue)),
      ],
    );
  }

  Widget _stageChip(String label, OrderStage? stage, int count, Color color) {
    final selected = _stageFilter == stage;
    return ChoiceChip(
      selected: selected,
      onSelected: (_) => setState(() => _stageFilter = stage),
      showCheckmark: false,
      backgroundColor: Colors.white,
      selectedColor: color.withValues(alpha: 0.15),
      side: BorderSide(
          color: selected ? color : AppColors.border,
          width: selected ? 1.4 : 1),
      avatar: CircleAvatar(backgroundColor: color, radius: 5),
      label: Text('$label ($count)'),
      labelStyle: TextStyle(
        fontSize: 12,
        fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
        color: selected ? color : AppColors.textBody,
      ),
    );
  }

  Widget _salidaCard(SalidaRow r) {
    final o = r.order;
    final color = Color(r.stage.colorValue);
    return Card(
      clipBehavior: Clip.antiAlias,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(width: 6, color: color),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'O/Servicio ${o.os} · ${o.client.ruc} - '
                            '${o.client.name}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.steel,
                                fontSize: 12.5),
                          ),
                        ),
                        const SizedBox(width: 6),
                        StatusPill.tint(
                            r.tipo.isNotEmpty ? r.tipo : r.stage.label,
                            color: color),
                      ],
                    ),
                    const SizedBox(height: 6),
                    if (_detalleVehiculo(r).isNotEmpty) ...[
                      Text(_detalleVehiculo(r),
                          style:
                              const TextStyle(fontSize: 11.5, height: 1.35)),
                      const SizedBox(height: 4),
                    ],
                    Text('Taller: ${r.taller}',
                        style: const TextStyle(
                            fontSize: 11.5, color: Colors.black54)),
                    Text('Entrega Cliente: ${r.entregaCliente}',
                        style: const TextStyle(
                            fontSize: 11.5, color: Colors.black54)),
                    // Solo las órdenes en Control pueden enviarse a Salida.
                    if (r.stage == OrderStage.control) ...[
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerRight,
                        child: OutlinedButton.icon(
                          onPressed: _generando == null
                              ? () => _enviarASalida(r)
                              : null,
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Color(OrderStage.salida.colorValue),
                            side: BorderSide(
                                color: Color(OrderStage.salida.colorValue)),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                            minimumSize: const Size(0, 34),
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                          ),
                          icon: _generando == o.os
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2))
                              : const Icon(Icons.logout, size: 16),
                          label: Text(
                              _generando == o.os
                                  ? 'Generando…'
                                  : 'Generar Salida',
                              style: const TextStyle(fontSize: 12)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Detalle del vehículo: `VEHI` del API o el resumen de los datos de
  /// ejemplo.
  String _detalleVehiculo(SalidaRow r) => r.vehiculo.isNotEmpty
      ? r.vehiculo
      : r.order.vehicle.placa.isEmpty && r.order.vehicle.chasis.isEmpty
      ? ''
      : r.order.vehicle.resumen;

  /// Solo en etapa Control (el botón no aparece en las demás). Mensaje y
  /// colores de Android; con *Sí* se genera la salida
  /// (GenerarEntregaVehiculo, que crea el acta sin enviarla), el cliente
  /// revisa y firma el acta y GenerarDocumentoPdf le adjunta la firma.
  Future<void> _enviarASalida(SalidaRow r) async {
    if (r.stage != OrderStage.control) return;
    const etiqueta = TextStyle(color: Color(0xFF30535F));
    const valor =
        TextStyle(color: Color(0xFF004993), fontWeight: FontWeight.w600);
    final cliente = r.order.client.name.isNotEmpty
        ? r.order.client.name
        : r.order.client.ruc;
    final confirmar = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Mensaje de confirmación'),
        content: Text.rich(
          TextSpan(
            style: const TextStyle(fontSize: 14, height: 1.4),
            children: [
              const TextSpan(
                  text: 'Desea Generar la Salida de la Orden de Servicio.: ',
                  style: etiqueta),
              TextSpan(text: r.order.os, style: valor),
              const TextSpan(text: '\nCliente.: ', style: etiqueta),
              TextSpan(text: cliente, style: valor),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('No'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: Color(OrderStage.salida.colorValue)),
            child: const Text('Sí'),
          ),
        ],
      ),
    );
    if (confirmar != true || !mounted) return;
    // Modo debug: lo que se enviará (query de GenerarEntregaVehiculo).
    final ses = Repositories.session;
    final enviar = await JsonPreviewDialog.mostrar(
      context,
      JsonPreviewDialog(
        json: JsonPreviewDialog.formatear(SalidaMapper.generar(
          r,
          usuario: ses?.usuarioId ?? '',
          subsidiaria: ses?.subsidiaria.codigo ?? '',
        )),
        subtitulo: 'GET /GenerarEntregaVehiculo · todavía no se ha enviado',
      ),
    );
    if (enviar != true || !mounted) return;
    setState(() => _generando = r.order.os);
    try {
      final resp = await Repositories.taller.generarSalida(r);
      unawaited(Repositories.taller.actualizarOrden(
        EventoOrden.salida,
        ordenId: r.order.idOrdenServicio,
        orden: r.order.os,
      ));
      if (!mounted) return;
      // Respuesta del servidor solo con MODO_DEBUG (como las demás
      // pantallas); el usuario ve el aviso original.
      await RespuestaDialog.mostrar(
        context,
        RespuestaDialog(
            metodo: 'GET /GenerarEntregaVehiculo', ok: true, texto: resp),
      );
      if (!mounted) return;
      // El acta ya existe: el cliente la revisa y firma (opcional).
      final firma = await Navigator.push<String>(
        context,
        MaterialPageRoute(builder: (_) => ActaEntregaScreen(row: r)),
      );
      if (!mounted) return;
      await _generarActa(r, firma ?? '');
      if (!mounted) return;
      setState(() {
        _generando = null;
        r.stage = OrderStage.salida;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Color(OrderStage.salida.colorValue),
          content: Text('O/Servicio ${r.order.os} enviada a Salida.'),
        ),
      );
      // Vuelve a consultar: la lista y los contadores quedan como en el
      // servidor (la OS ya no debe seguir en Control).
      await _buscar();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _generando = null);
      // Mismo aviso de error que las demás pantallas (RespuestaDialog).
      await RespuestaDialog.mostrar(
        context,
        RespuestaDialog(
            metodo: 'GET /GenerarEntregaVehiculo',
            ok: false,
            texto: RespuestaDialog.deError(e)),
      );
    }
  }

  /// Acta de entrega en PDF con la [firma] del cliente (vacía si no firmó):
  /// GenerarEntregaVehiculo va con `envio` "N" y el acta se envía desde aquí.
  /// Si falla se puede reintentar, porque la salida ya quedó generada.
  Future<void> _generarActa(SalidaRow r, String firma) async {
    final ses = Repositories.session;
    final dto = DocumentoPdf.deOrden(
      r.order,
      tipo: DocumentoPdf.entrega,
      usuario: ses?.usuarioId ?? '',
      subsidiaria: ses?.subsidiaria.codigo ?? '',
      firma: firma,
    );
    while (mounted) {
      try {
        final resp = await Repositories.taller.generarDocumentoPdf(dto);
        if (!mounted) return;
        await RespuestaDialog.mostrar(
          context,
          RespuestaDialog(
              metodo: 'POST /GenerarDocumentoPdf', ok: true, texto: resp),
        );
        return;
      } on ApiException catch (e) {
        if (!mounted) return;
        final reintentar = await RespuestaDialog.mostrar(
          context,
          RespuestaDialog(
            metodo: 'POST /GenerarDocumentoPdf',
            ok: false,
            texto: 'No se generó el acta de entrega con la firma del '
                'cliente.\n${RespuestaDialog.deError(e)}',
            accion: 'Reintentar',
          ),
        );
        if (reintentar != true) return;
      }
    }
  }
}
