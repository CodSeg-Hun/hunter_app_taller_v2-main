import 'dart:async';

import 'package:flutter/material.dart';

import '../../models/workshop_models.dart';
import '../../repositories/api_client.dart';
import '../../repositories/app_repositories.dart';
import '../../repositories/chequeo_form_mapper.dart';
import '../../repositories/taller_repository.dart';
import '../../theme/app_theme.dart';
import '../../widgets/acta_pdf.dart';
import '../../widgets/common.dart';
import '../../widgets/json_preview_dialog.dart';
import '../../widgets/respuesta_dialog.dart';
import 'chequeo_form_screen.dart';

/// Paso intermedio tras aceptar trabajar la O/Trabajo: valida la recepción
/// realizada previamente marcándola Con Novedad / Sin Novedad y registrando un
/// comentario. "Grabar" envía el comentario (RecepcionDocumentoTecnico) y
/// levanta el formulario de chequeo.
class ChequeoRecepcionScreen extends StatefulWidget {
  const ChequeoRecepcionScreen({
    super.key,
    required this.workOrder,
    this.ordenes,
    this.recargarOts,
  });

  final WorkOrder workOrder;

  /// Todas las O/Trabajo de la OS en la lista: van juntas al chequeo.
  final List<WorkOrder>? ordenes;

  /// Pasa al chequeo: repite la consulta del listado al grabar.
  final Future<List<WorkOrder>> Function()? recargarOts;

  @override
  State<ChequeoRecepcionScreen> createState() => _ChequeoRecepcionScreenState();
}

class _ChequeoRecepcionScreenState extends State<ChequeoRecepcionScreen> {
  bool? _conNovedad; // null = sin elegir
  final _recepcionCtrl = TextEditingController();

  /// El comentario ya se grabó: *Grabar* pasa a *Continuar al chequeo* para
  /// no enviar dos veces lo mismo. Vuelve a false solo si el TEXTO cambia
  /// (el controlador también avisa al mover el cursor o tocar el campo).
  bool _guardado = false;
  String _textoGuardado = '';

  @override
  void initState() {
    super.initState();
    _recepcionCtrl.addListener(() {
      if (_guardado &&
          mounted &&
          _recepcionCtrl.text.trim() != _textoGuardado) {
        setState(() => _guardado = false);
      }
    });
  }

  @override
  void dispose() {
    _recepcionCtrl.dispose();
    super.dispose();
  }

  void _limpiar() {
    setState(() {
      _conNovedad = null;
      _guardado = false;
      _recepcionCtrl.clear();
    });
  }

  bool _enviando = false;

  /// Dedos sobre el acta. Mientras haya alguno la lista no se desplaza: si no,
  /// la lista se queda con el arrastre vertical y el PDF no se puede recorrer.
  int _dedosEnActa = 0;

  void _dedoEnActa(int cambio) =>
      setState(() => _dedosEnActa = (_dedosEnActa + cambio).clamp(0, 10));

  /// Grabar: envía el comentario del técnico sobre la recepción
  /// (`POST /RecepcionDocumentoTecnico`, opción 7) mostrando antes el JSON y
  /// después la respuesta del servidor. Desde la respuesta se sigue al
  /// formulario de chequeo.
  Future<void> _grabar() async {
    if (_conNovedad == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.editable,
          content: Text('Selecciona Con Novedad o Sin Novedad.'),
        ),
      );
      return;
    }
    // La observación es lo que guarda RecepcionDocumentoTecnico; obligatoria
    // solo Con Novedad.
    if (_conNovedad! && _recepcionCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: AppColors.editable,
          content: Text('Escribe la observación en el campo Recepción.'),
        ),
      );
      return;
    }
    final s = Repositories.session;
    final dto = ChequeoFormMapper.recepcionTecnico(
        // Código de Netsuite del técnico: con el usuarioId, Netsuite rechaza
        // custrecord_ht_ot_tecnicoasignacion.
        usuario: ChequeoFormMapper.tecnicoNetsuite(widget.workOrder, s),
        subsidiaria: s?.subsidiaria.codigo ?? '',
        w: widget.workOrder,
        comentario: _recepcionCtrl.text.trim());
    final enviar = await JsonPreviewDialog.mostrar(
      context,
      JsonPreviewDialog(
        json: JsonPreviewDialog.formatear(dto),
        subtitulo: 'POST /RecepcionDocumentoTecnico · todavía no se ha enviado',
      ),
    );
    if (enviar != true || !mounted) return;
    setState(() => _enviando = true);
    var ok = true;
    String texto;
    try {
      texto = await Repositories.taller.guardarRecepcionTecnico(dto);
      unawaited(Repositories.taller.actualizarOrden(
        EventoOrden.chequeo,
        ordenId: widget.workOrder.idOrdenServicio,
        orden: widget.workOrder.os,
      ));
    } on ApiException catch (e) {
      ok = false;
      texto = RespuestaDialog.deError(e);
    }
    if (!mounted) return;
    final enviado = dto['comentario'] ?? '';
    setState(() {
      _enviando = false;
      _textoGuardado = enviado;
      // Si el texto se editó durante el envío, lo grabado es el anterior.
      _guardado = ok && _recepcionCtrl.text.trim() == enviado;
    });
    final seguir = await RespuestaDialog.mostrar(
      context,
      RespuestaDialog(
        metodo: 'POST /RecepcionDocumentoTecnico · ${widget.workOrder.os}',
        ok: ok,
        texto: texto,
        // Solo se sigue al chequeo si el comentario quedó grabado; si falló,
        // se corrige y se vuelve a grabar.
        accion: ok ? 'Continuar al chequeo' : null,
      ),
    );
    if (seguir != true || !mounted) return;
    await _irAlChequeo();
  }

  /// Abre el formulario de chequeo y, al volver, devuelve al listado si el
  /// chequeo se grabó (para limpiar la búsqueda).
  Future<void> _irAlChequeo() async {
    final conNovedad = _conNovedad;
    if (conNovedad == null) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
        backgroundColor: AppColors.editable,
        content: Text('Selecciona Con Novedad o Sin Novedad.'),
      ));
      return;
    }
    final chequeada = await Navigator.push<ResultadoChequeo>(
      context,
      MaterialPageRoute(
        builder: (_) => ChequeoFormScreen(
          workOrder: widget.workOrder,
          conNovedad: conNovedad,
          ordenes: widget.ordenes,
          recargarOts: widget.recargarOts,
        ),
      ),
    );
    if (mounted) Navigator.pop(context, chequeada);
  }

  @override
  Widget build(BuildContext context) {
    // Sin Atrás mientras se envía el comentario (hasta 45 s).
    return PopScope(
      canPop: !_enviando,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) {
          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            backgroundColor: AppColors.editable,
            content: Text('Espera a que termine el envío.'),
          ));
        }
      },
      child: _pantalla(context),
    );
  }

  Widget _pantalla(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Recepción de Taller · ${widget.workOrder.os}'),
      ),
      body: ListView(
        physics: _dedosEnActa > 0 ? const NeverScrollableScrollPhysics() : null,
        children: [
          const SectionHeader('Recepción de Taller (PDF)'),
          // Acta de recepción (RutaDocumentoFirma).
          Listener(
            onPointerDown: (_) => _dedoEnActa(1),
            onPointerUp: (_) => _dedoEnActa(-1),
            onPointerCancel: (_) => _dedoEnActa(-1),
            child: ActaPdf(
              ruta: () => Repositories.taller.fetchRutaActa(widget.workOrder),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Sin cambios mientras se envía (lo enviado debe coincidir
                // con lo que se ve).
                IgnorePointer(
                  ignoring: _enviando,
                  child: RadioGroup<bool>(
                  groupValue: _conNovedad,
                  onChanged: (v) => setState(() => _conNovedad = v),
                  child: const Row(
                    children: [
                      Radio<bool>(value: true),
                      Text('Con Novedades'),
                      SizedBox(width: 16),
                      Radio<bool>(value: false),
                      Text('Sin Novedades'),
                    ],
                  ),
                ),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _recepcionCtrl,
                  enabled: !_enviando,
                  maxLines: 2,
                  maxLength: 200,
                  decoration: const InputDecoration(
                    labelText: 'Recepción',
                    filled: true,
                    fillColor: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              OutlinedButton.icon(
                onPressed: _enviando ? null : _limpiar,
                icon: const Icon(Icons.clear),
                label: const Text('Limpiar'),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: _enviando
                    ? null
                    : _guardado
                        ? _irAlChequeo
                        : _grabar,
                icon: Icon(_guardado ? Icons.arrow_forward : Icons.save),
                label: Text(_enviando
                    ? 'Enviando…'
                    : _guardado
                        ? 'Continuar al chequeo'
                        : 'Grabar'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
