import 'dart:convert';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Trazos de la firma del cliente; [base64] la exporta en PNG.
class FirmaController extends ChangeNotifier {
  final List<List<Offset>> _trazos = [];

  /// Tamaño del recuadro en pantalla (lo fija [FirmaPad] al dibujarse).
  Size _tamano = Size.zero;

  bool get vacia => _trazos.every((t) => t.isEmpty);

  void _empezar(Offset p) {
    _trazos.add([p]);
    notifyListeners();
  }

  void _seguir(Offset p) {
    if (_trazos.isEmpty) return;
    _trazos.last.add(p);
    notifyListeners();
  }

  void limpiar() {
    _trazos.clear();
    notifyListeners();
  }

  /// PNG en base64 a la mitad del tamaño en pantalla, sobre fondo blanco:
  /// cuanto más chica, más rápido viaja en GenerarDocumentoPdf. `''` si no
  /// hay firma.
  Future<String> base64() async {
    if (vacia || _tamano.isEmpty) return '';
    const escala = 0.5;
    final grabadora = ui.PictureRecorder();
    final canvas = Canvas(grabadora)..scale(escala);
    canvas.drawRect(Offset.zero & _tamano, Paint()..color = Colors.white);
    _pintar(canvas, _trazos);
    final imagen = await grabadora.endRecording().toImage(
      (_tamano.width * escala).ceil(),
      (_tamano.height * escala).ceil(),
    );
    final datos = await imagen.toByteData(format: ui.ImageByteFormat.png);
    imagen.dispose();
    return datos == null ? '' : base64Encode(datos.buffer.asUint8List());
  }
}

void _pintar(Canvas canvas, List<List<Offset>> trazos) {
  final lapiz = Paint()
    ..color = Colors.black
    ..strokeWidth = 3
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round
    ..style = PaintingStyle.stroke;
  for (final t in trazos) {
    if (t.length == 1) {
      canvas.drawPoints(ui.PointMode.points, t, lapiz);
      continue;
    }
    final camino = Path()..moveTo(t.first.dx, t.first.dy);
    for (final p in t.skip(1)) {
      camino.lineTo(p.dx, p.dy);
    }
    canvas.drawPath(camino, lapiz);
  }
}

/// Recuadro donde el cliente firma con el dedo.
class FirmaPad extends StatelessWidget {
  const FirmaPad({super.key, required this.controller, this.alto = 180});

  final FirmaController controller;
  final double alto;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: alto,
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(8),
      ),
      child: ClipRect(
        child: LayoutBuilder(
          builder: (context, c) {
            final tamano = Size(c.maxWidth, c.maxHeight);
            controller._tamano = tamano;
            Offset dentro(Offset p) => Offset(
              p.dx.clamp(0, tamano.width),
              p.dy.clamp(0, tamano.height),
            );
            return GestureDetector(
              onPanStart: (d) => controller._empezar(dentro(d.localPosition)),
              onPanUpdate: (d) => controller._seguir(dentro(d.localPosition)),
              child: CustomPaint(
                painter: _FirmaPainter(controller),
                size: Size.infinite,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Ventana para que el cliente firme (fuera de las listas que se desplazan).
/// Devuelve la firma en PNG base64 (`''` si acepta sin firmar) o `null` si
/// se cancela.
Future<String?> pedirFirma(BuildContext context) {
  final firma = FirmaController();
  return showDialog<String>(
    context: context,
    barrierDismissible: false,
    builder: (ctx) => AlertDialog(
      title: const Text('Firma del cliente'),
      content: SizedBox(
        width: 560,
        child: FirmaPad(controller: firma, alto: 220),
      ),
      actions: [
        TextButton(onPressed: firma.limpiar, child: const Text('Limpiar')),
        TextButton(
          onPressed: () => Navigator.pop(ctx),
          child: const Text('Cancelar'),
        ),
        ElevatedButton(
          onPressed: () async {
            final base64 = await firma.base64();
            if (ctx.mounted) Navigator.pop(ctx, base64);
          },
          child: const Text('Aceptar'),
        ),
      ],
    ),
  ).whenComplete(firma.dispose);
}

class _FirmaPainter extends CustomPainter {
  _FirmaPainter(this.c) : super(repaint: c);

  final FirmaController c;

  @override
  void paint(Canvas canvas, Size size) => _pintar(canvas, c._trazos);

  @override
  bool shouldRepaint(_FirmaPainter old) => old.c != c;
}
