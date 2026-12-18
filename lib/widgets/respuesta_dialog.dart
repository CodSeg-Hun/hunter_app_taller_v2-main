import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/app_config.dart';
import '../repositories/api_client.dart';
import '../theme/app_theme.dart';

/// Ventana "Respuesta del servidor" tras cada POST: muestra si se guardó y el
/// texto devuelto, para saber qué falta enviar. Devuelve `true` si se pulsa
/// [accion].
class RespuestaDialog extends StatelessWidget {
  const RespuestaDialog({
    super.key,
    required this.metodo,
    required this.ok,
    required this.texto,
    this.accion,
  });

  /// P. ej. "POST /Grabatrabajos".
  final String metodo;
  final bool ok;

  /// Respuesta del servidor o detalle del error.
  final String texto;

  /// Botón opcional además de *Cerrar* (p. ej. "Continuar al chequeo").
  final String? accion;

  /// Detalle de un error del API: mensaje, código HTTP y cuerpo recibido.
  static String deError(ApiException e) => e.detalle;

  /// Muestra [dialogo] y devuelve `true` si se pulsa su [accion]. Sin
  /// [AppConfig.modoDebug] (versión del usuario final) no muestra la respuesta
  /// técnica: si se guardó y no hay [accion], nada (avisa cada pantalla); si
  /// no, una ventana simple con el primer renglón del mensaje.
  static Future<bool?> mostrar(
    BuildContext context,
    RespuestaDialog dialogo,
  ) async {
    if (AppConfig.modoDebug) {
      return showDialog<bool>(context: context, builder: (_) => dialogo);
    }
    if (dialogo.ok && dialogo.accion == null) return null;
    final ok = dialogo.ok;
    final motivo = dialogo.texto.trim().split('\n').first;
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: [
            Icon(
              ok ? Icons.check_circle : Icons.error,
              color: ok ? AppColors.accent : AppColors.editable,
            ),
            const SizedBox(width: 8),
            Expanded(child: Text(ok ? 'Guardado' : 'No se guardó')),
          ],
        ),
        content: Text(
          ok
              ? 'Se guardó correctamente.'
              : '${motivo.isEmpty ? 'Ocurrió un error.' : motivo}\n\n'
                    'Intenta de nuevo. Si el problema sigue, avisa a sistemas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cerrar'),
          ),
          if (dialogo.accion != null)
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(dialogo.accion!),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final color = ok ? AppColors.accent : AppColors.editable;
    return AlertDialog(
      title: Row(
        children: [
          Icon(ok ? Icons.check_circle : Icons.error, color: color),
          const SizedBox(width: 8),
          Expanded(child: Text(ok ? 'Respuesta del servidor' : 'No se guardó')),
        ],
      ),
      content: SizedBox(
        width: 640,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              metodo,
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
                    texto.trim().isEmpty ? '(respuesta vacía)' : texto,
                    style: const TextStyle(
                      fontFamily: 'monospace',
                      fontSize: 12,
                      height: 1.35,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton.icon(
          onPressed: () => Clipboard.setData(ClipboardData(text: texto)),
          icon: const Icon(Icons.copy, size: 18),
          label: const Text('Copiar'),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cerrar'),
        ),
        if (accion != null)
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(accion!),
          ),
      ],
    );
  }
}
