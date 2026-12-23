@Tags(['live'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:app_taller_lt/models/session_models.dart';
import 'package:app_taller_lt/models/subsidiaria.dart';
import 'package:app_taller_lt/repositories/api_client.dart';
import 'package:app_taller_lt/repositories/api_taller.dart';
import 'package:app_taller_lt/repositories/api_taller_repository.dart';

/// Spec 009 · Control de Calidad: consulta REAL (solo lectura) con el mismo
/// código que *Buscar* (`fetchControlCalidad`).
///
///   `CAL_OS=1025141809 CAL_USUARIO=1617 \`
///   `flutter test test/live/calidad_consulta_live_test.dart`
Map<String, dynamic>? _leer(String path) {
  final f = File(path);
  if (!f.existsSync()) return null;
  return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
}

void main() {
  final desa = _leer('config/desa.json');
  final env = Platform.environment;
  final os = env['CAL_OS'] ?? '';
  final usuario = env['CAL_USUARIO'] ?? '';
  final skip = desa == null
      ? 'Falta config/desa.json'
      : os.isEmpty || usuario.isEmpty
      ? 'Define CAL_OS y CAL_USUARIO'
      : null;

  test(
    'ConsultarDatosControlNetsuite 1, 2 y 3',
    () async {
      final repo = ApiTallerRepository(
        api: ApiTaller(
          baseUrl: desa!['API_BASE_URL'] as String,
          usuarioApi: desa['API_USUARIO'] as String,
          claveApi: desa['API_CLAVE'] as String,
          api: ApiClient(),
        ),
        sesion: () => UserSession(
          token: '',
          usuario: 'prueba',
          nombre: 'SUPERVISOR',
          rol: 'S',
          pantallas: RolePermissions.pantallasDe('S')!,
          subsidiaria: Subsidiaria.ecuador,
          usuarioId: usuario,
        ),
      );
      final c = await repo.fetchControlCalidad(os);
      // ignore: avoid_print
      print('O/T: ${c.ordenes.map((o) => '${o.ordenTrabajo} ${o.estadoOT}')}\n'
          'Parámetros: ${c.parametros.map((p) => '${p.secuencial}/${p.tipo}')}\n'
          'Dispositivo: ${c.dispositivo?.marca} ${c.dispositivo?.modelo} '
          'vid ${c.dispositivo?.vid}');
      expect(c.ordenes, isNotEmpty);
    },
    skip: skip,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
