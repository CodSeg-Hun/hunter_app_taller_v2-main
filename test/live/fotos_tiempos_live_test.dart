@Tags(['live'])
library;

import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:app_taller_lt/repositories/api_client.dart';
import 'package:app_taller_lt/repositories/api_taller.dart';

/// Spec 005 · SC-002: prueba REAL de `POST /ImagentoServerRecepcion` (formato y
/// tiempos). Crea fotos en la orden indicada: ejecutar solo con autorización.
///
///   `FOTOS_ORDEN=idOrdenServicio FOTOS_USUARIO=usuarioId \`
///     flutter test test/live/fotos_tiempos_live_test.dart
///
/// Nunca imprime el token ni el base64.
Map<String, dynamic>? _leer(String path) {
  final f = File(path);
  if (!f.existsSync()) return null;
  return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
}

/// PNG RGB válido con píxeles aleatorios (no comprime), de ~[kb] KB.
Uint8List _png(int kb, Random rnd) {
  final lado = sqrt(kb * 1024 / 3).round();
  final raw = BytesBuilder();
  for (var y = 0; y < lado; y++) {
    raw.addByte(0); // filtro "none"
    raw.add(List<int>.generate(lado * 3, (_) => rnd.nextInt(256)));
  }
  Uint8List chunk(String tipo, List<int> datos) {
    final t = ascii.encode(tipo);
    final crc = _crc32([...t, ...datos]);
    return Uint8List.fromList([
      ..._u32(datos.length),
      ...t,
      ...datos,
      ..._u32(crc),
    ]);
  }

  final ihdr = [..._u32(lado), ..._u32(lado), 8, 2, 0, 0, 0];
  return Uint8List.fromList([
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A, //
    ...chunk('IHDR', ihdr),
    ...chunk('IDAT', ZLibEncoder().convert(raw.takeBytes())),
    ...chunk('IEND', const []),
  ]);
}

List<int> _u32(int v) => [
  (v >> 24) & 0xFF,
  (v >> 16) & 0xFF,
  (v >> 8) & 0xFF,
  v & 0xFF,
];

int _crc32(List<int> data) {
  var c = 0xFFFFFFFF;
  for (final b in data) {
    c ^= b;
    for (var k = 0; k < 8; k++) {
      c = (c & 1) != 0 ? (c >> 1) ^ 0xEDB88320 : c >> 1;
    }
  }
  return c ^ 0xFFFFFFFF;
}

void main() {
  final desa = _leer('config/desa.json');
  final orden = Platform.environment['FOTOS_ORDEN'] ?? '';
  final usuario = Platform.environment['FOTOS_USUARIO'] ?? '';
  final skip = desa == null
      ? 'Falta config/desa.json'
      : orden.isEmpty || usuario.isEmpty
      ? 'Define FOTOS_ORDEN y FOTOS_USUARIO (prueba autorizada)'
      : null;

  test(
    'ImagentoServerRecepcion: formato y tiempos por tamaño',
    () async {
      final base = (desa!['API_BASE_URL'] as String).replaceAll(
        RegExp(r'/$'),
        '',
      );
      final api = ApiTaller(
        baseUrl: base,
        usuarioApi: desa['API_USUARIO'] as String,
        claveApi: desa['API_CLAVE'] as String,
        api: ApiClient(),
      );
      final token = await api.tokens.obtener();
      final url = Uri.parse('$base/ImagentoServerRecepcion');
      final rnd = Random(21);
      final client = http.Client();

      Map<String, String> campos(int sec, String b64) => {
        'orden': orden,
        'usuario': usuario,
        'archivobit': b64,
        'origen': 'REC',
        'secuencial': '$sec',
        'subsidiaria': '2',
      };

      Future<(int, String, int)> enviar(
        String formato,
        Map<String, String> c,
      ) async {
        final sw = Stopwatch()..start();
        final req = http.Request('POST', url)
          ..headers['Authorization'] = 'Bearer $token'
          ..headers['Accept'] = 'application/json';
        if (formato == 'json') {
          req.headers['Content-Type'] = 'application/json; charset=utf-8';
          req.body = jsonEncode(c);
        } else {
          req.bodyFields = c; // application/x-www-form-urlencoded
        }
        final res = await http.Response.fromStream(
          await client.send(req),
        ).timeout(const Duration(seconds: 120));
        sw.stop();
        final cuerpo = res.body.length > 160
            ? '${res.body.substring(0, 160)}…'
            : res.body;
        return (res.statusCode, cuerpo, sw.elapsedMilliseconds);
      }

      // 1) Formato: JSON (Swagger); si no lo acepta, formulario.
      final prueba = base64Encode(_png(100, rnd));
      var formato = 'json';
      var r = await enviar(formato, campos(1, prueba));
      // ignore: avoid_print
      print('JSON → HTTP ${r.$1} · ${r.$3} ms · respuesta: ${r.$2}');
      if (r.$1 >= 400) {
        formato = 'form';
        r = await enviar(formato, campos(1, prueba));
        // ignore: avoid_print
        print('FORM → HTTP ${r.$1} · ${r.$3} ms · respuesta: ${r.$2}');
      }
      expect(
        r.$1,
        inInclusiveRange(200, 299),
        reason: 'ningún formato aceptado',
      );

      // 2) Tiempos por tamaño con el formato aceptado.
      final tiempos = <String>[];
      for (final (sec, kb) in [(1, 100), (2, 400), (3, 1000)]) {
        final img = _png(kb, rnd);
        final b64 = base64Encode(img);
        final (status, cuerpo, ms) = await enviar(formato, campos(sec, b64));
        final linea =
            'secuencial $sec · imagen ${img.length ~/ 1024} KB · '
            'base64 ${b64.length ~/ 1024} KB · HTTP $status · $ms ms · $cuerpo';
        tiempos.add(linea);
        // ignore: avoid_print
        print(linea);
        expect(status, inInclusiveRange(200, 299));
      }
      client.close();
      // ignore: avoid_print
      print('Formato aceptado: $formato\n${tiempos.join('\n')}');
    },
    skip: skip,
    timeout: const Timeout(Duration(minutes: 5)),
  );
}
