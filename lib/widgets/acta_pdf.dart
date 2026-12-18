import 'dart:async';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:pdfx/pdfx.dart';

import '../repositories/api_client.dart';
import '../theme/app_theme.dart';

/// Acta (PDF): pide su ruta con [ruta] (`RutaDocumentoFirma`), la descarga
/// y la muestra con zoom. Si falla muestra el motivo y *Reintentar* sin
/// bloquear el resto de la pantalla.
class ActaPdf extends StatefulWidget {
  const ActaPdf({
    super.key,
    required this.ruta,
    this.nombre = 'acta de recepción',
    this.alto = 420,
  });

  final Future<String> Function() ruta;

  /// Para los mensajes ("No se encontró el acta de entrega…").
  final String nombre;
  final double alto;

  @override
  State<ActaPdf> createState() => _ActaPdfState();
}

class _ActaPdfState extends State<ActaPdf> {
  /// Mismo tiempo de espera que las consultas del API.
  static const _timeout = Duration(seconds: 90);

  PdfControllerPinch? _controller;
  String? _error;
  bool _cargando = true;

  @override
  void initState() {
    super.initState();
    _cargar();
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _cargar() async {
    setState(() {
      _cargando = true;
      _error = null;
    });
    try {
      final ruta = await widget.ruta();
      if (ruta.isEmpty) {
        throw const ApiException('El servidor no devolvió la ruta del acta.');
      }
      // La ruta trae tildes ("Acta_Recepción_Vehículo_…"): se codifican.
      final res = await http
          .get(Uri.parse(Uri.encodeFull(ruta)))
          .timeout(_timeout);
      if (res.statusCode == 404) {
        throw ApiException('No se encontró el ${widget.nombre} de esta O/S.');
      }
      if (res.statusCode != 200) {
        throw ApiException('No se pudo descargar el acta (${res.statusCode}).');
      }
      final anterior = _controller;
      _controller = PdfControllerPinch(
        document: PdfDocument.openData(res.bodyBytes),
      );
      anterior?.dispose();
    } on ApiException catch (e) {
      _error = e.message;
    } on TimeoutException {
      _error = 'El acta tardó demasiado en descargarse.';
    } on Exception {
      _error = 'No se pudo descargar el acta. Revisa la conexión.';
    }
    if (mounted) setState(() => _cargando = false);
  }

  @override
  Widget build(BuildContext context) {
    final controller = _controller;
    return Container(
      height: widget.alto,
      color: Colors.black12,
      alignment: Alignment.center,
      child: _cargando
          ? const CircularProgressIndicator()
          : _error != null || controller == null
          ? Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.picture_as_pdf,
                    size: 48,
                    color: Colors.black38,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _error ?? 'Sin acta.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(color: AppColors.editable),
                  ),
                  TextButton(
                    onPressed: _cargar,
                    child: const Text('Reintentar'),
                  ),
                ],
              ),
            )
          : PdfViewPinch(controller: controller),
    );
  }
}
