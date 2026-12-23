@Tags(['live'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:app_taller_lt/repositories/api_client.dart';
import 'package:app_taller_lt/repositories/api_taller.dart';

/// Salida de Vehículos: consulta REAL (solo lectura) de
/// `GET /ConsultaRecepcionGeneral` con `opcion` 8 (lista) y 9 (valores), para
/// ver la forma de la respuesta.
///
///   `SAL_USUARIO=1617 SAL_DESDE=01/11/2026 SAL_HASTA=23/11/2026 \`
///   `flutter test test/live/salida_consulta_live_test.dart`
Map<String, dynamic>? _leer(String path) {
  final f = File(path);
  if (!f.existsSync()) return null;
  return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
}

void main() {
  final desa = _leer('config/desa.json');
  final env = Platform.environment;
  final usuario = env['SAL_USUARIO'] ?? '';
  final skip = desa == null
      ? 'Falta config/desa.json'
      : usuario.isEmpty
      ? 'Define SAL_USUARIO'
      : null;

  for (final opcion in ['8', '9']) {
    test(
      'ConsultaRecepcionGeneral opcion $opcion',
      () async {
        final api = ApiTaller(
          baseUrl: desa!['API_BASE_URL'] as String,
          usuarioApi: desa['API_USUARIO'] as String,
          claveApi: desa['API_CLAVE'] as String,
          api: ApiClient(),
        );
        final r = await api.get('ConsultaRecepcionGeneral', {
          'opcion': opcion,
          'fechaini': env['SAL_DESDE'] ?? '01/11/2026',
          'fechafin': env['SAL_HASTA'] ?? '23/11/2026',
          'usuario': usuario,
          'subsidiaria': '2',
        }, timeout: const Duration(seconds: 90));
        final texto = r is String ? r : jsonEncode(r);
        // ignore: avoid_print
        print('OPCION $opcion (${texto.length} car.)\n'
            '${texto.length > 4000 ? texto.substring(0, 4000) : texto}');
      },
      skip: skip,
      timeout: const Timeout(Duration(minutes: 3)),
    );
  }
}
