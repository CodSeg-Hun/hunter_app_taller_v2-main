import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_config.dart';
import '../theme/app_theme.dart';

/// Ventana "JSON a enviar" antes de cada POST: muestra la cadena tal cual se
/// enviará y devuelve `true` solo si se pulsa el botón principal.
class JsonPreviewDialog extends StatefulWidget {
  const JsonPreviewDialog({
    super.key,
    required this.json,
    required this.subtitulo,
    this.titulo = 'JSON a enviar',
    this.aviso,
    this.accion = 'Enviar',
    this.icono = Icons.send,
    this.habilitado = true,
  });

  /// Cadena JSON ya formateada (ver [formatear]).
  final String json;

  /// Método y estado, p. ej. "POST /GuardaRecepcionNuevo · todavía no se ha
  /// enviado".
  final String subtitulo;
  final String titulo;

  /// Advertencia en rojo bajo el JSON (p. ej. fotos que faltan).
  final String? aviso;

  /// Texto e ícono del botón principal y si se puede pulsar.
  final String accion;
  final IconData icono;
  final bool habilitado;

  static String formatear(Object? valor) =>
      const JsonEncoder.withIndent('  ').convert(valor);

  /// Muestra [dialogo] y devuelve `true` si se pulsa *Enviar*. Sin
  /// [AppConfig.modoDebug] (versión del usuario final) no muestra el JSON:
  /// envía directo o, si no está [habilitado], solo avisa por qué no se puede.
  static Future<bool?> mostrar(
    BuildContext context,
    JsonPreviewDialog dialogo,
  ) async {
    if (AppConfig.modoDebug) {
      return showDialog<bool>(context: context, builder: (_) => dialogo);
    }
    final aviso = dialogo.aviso;
    if (!dialogo.habilitado) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          content: Text(aviso ?? 'Falta información para enviar.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Aceptar'),
            ),
          ],
        ),
      );
      return false;
    }
    if (aviso != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(backgroundColor: AppColors.editable, content: Text(aviso)),
      );
    }
    return true;
  }

  @override
  State<JsonPreviewDialog> createState() => _JsonPreviewDialogState();
}

class _JsonPreviewDialogState extends State<JsonPreviewDialog> {
  bool _copiado = false;

  Future<void> _copiar() async {
    await Clipboard.setData(ClipboardData(text: widget.json));
    if (mounted) setState(() => _copiado = true);
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.titulo),
      content: SizedBox(
        width: 640,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              widget.subtitulo,
              style: const TextStyle(color: Colors.black54, fontSize: 12.5),
            ),
            const SizedBox(height: 8),
            Flexible(
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.sectionBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: SingleChildScrollView(
                  child: SelectableText(
                    widget.json,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ),
              ),
            ),
            if (widget.aviso != null) ...[
              const SizedBox(height: 8),
              Text(
                widget.aviso!,
                style: const TextStyle(
                  color: AppColors.editable,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: _copiar,
          icon: Icon(_copiado ? Icons.check : Icons.copy, size: 18),
          label: Text(_copiado ? 'Copiado' : 'Copiar'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancelar'),
        ),
        ElevatedButton.icon(
          onPressed: widget.habilitado
              ? () => Navigator.pop(context, true)
              : null,
          icon: Icon(widget.icono, size: 18),
          label: Text(widget.accion),
        ),
      ],
    );
  }
}
