import 'package:flutter/material.dart';

import '../../models/workshop_models.dart';
import '../../repositories/app_repositories.dart';
import '../../widgets/acta_pdf.dart';
import '../../widgets/common.dart';
import '../../widgets/firma_pad.dart';

/// Acta de entrega (RutaDocumentoFirma tipo REVEH), que existe recién después
/// de GenerarEntregaVehiculo, para que el cliente la revise y firme
/// (opcional). Devuelve la firma en PNG base64 o `''` sin firma. No se puede
/// volver atrás: la salida ya está generada y falta enviar el acta.
class ActaEntregaScreen extends StatefulWidget {
  const ActaEntregaScreen({super.key, required this.row});

  final SalidaRow row;

  @override
  State<ActaEntregaScreen> createState() => _ActaEntregaScreenState();
}

class _ActaEntregaScreenState extends State<ActaEntregaScreen> {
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
          title: Text('Acta de Entrega · ${widget.row.order.os}'),
        ),
        body: Column(
          children: [
            Expanded(
              child: ActaPdf(
                ruta: () =>
                    Repositories.taller.fetchRutaActaEntrega(widget.row),
                nombre: 'acta de entrega',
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
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Color(OrderStage.salida.colorValue),
                  ),
                  icon: const Icon(Icons.send),
                  label: const Text('Enviar acta'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
