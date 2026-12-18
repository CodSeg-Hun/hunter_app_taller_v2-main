import 'package:flutter/material.dart';

import '../../models/reception_models.dart';
import '../../repositories/app_repositories.dart';
import '../../widgets/acta_pdf.dart';
import '../../widgets/common.dart';
import '../../widgets/firma_pad.dart';

/// Acta de recepción (RutaDocumentoFirma tipo RECEP), que existe recién
/// después de GuardaRecepcionNuevo, para que el cliente la revise y firme
/// (opcional). Devuelve la firma en PNG base64 o `''` sin firma. No se puede
/// volver atrás: la recepción ya está guardada y falta enviar el acta (como
/// `ActaEntregaScreen` en Salida).
class ActaRecepcionScreen extends StatefulWidget {
  const ActaRecepcionScreen({super.key, required this.order});

  final ServiceOrder order;

  @override
  State<ActaRecepcionScreen> createState() => _ActaRecepcionScreenState();
}

class _ActaRecepcionScreenState extends State<ActaRecepcionScreen> {
  final _firma = FirmaController();
  bool _exportando = false;

  @override
  void dispose() {
    _firma.dispose();
    super.dispose();
  }

  Future<void> _continuar() async {
    setState(() => _exportando = true);
    final base64 = await _firma.base64();
    if (!mounted) return;
    setState(() => _exportando = false);
    Navigator.pop(context, base64);
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: false,
          title: Text('Acta de Recepción · ${widget.order.os}'),
        ),
        body: Column(
          children: [
            Expanded(
              child: ActaPdf(
                ruta: () => Repositories.taller
                    .fetchRutaActaRecepcionMostrador(widget.order),
                nombre: 'acta de recepción',
                alto: double.infinity,
              ),
            ),
            const SectionHeader('Firma del cliente (opcional)'),
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
              child: FirmaPad(controller: _firma),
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
                  onPressed: _exportando ? null : _firma.limpiar,
                  icon: const Icon(Icons.clear),
                  label: const Text('Limpiar'),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: _exportando ? null : _continuar,
                  icon: const Icon(Icons.send),
                  label: const Text('Generar recepción'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
