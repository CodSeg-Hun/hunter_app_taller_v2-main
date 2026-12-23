@Tags(['live'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:app_taller_lt/models/subsidiaria.dart';
import 'package:app_taller_lt/repositories/api_auth_repository.dart';
import 'package:app_taller_lt/repositories/api_client.dart';
import 'package:app_taller_lt/repositories/api_taller.dart';
import 'package:app_taller_lt/repositories/api_taller_repository.dart';

/// Prueba REAL contra ApiTaller (Desa). Lee las credenciales de archivos que
/// no se versionan y nunca imprime el token ni las claves:
///
///   config/desa.json    → credenciales de servicio (ver desa.example.json)
///   config/prueba.json  → usuario del taller (ver prueba.example.json)
///
///   flutter test test/live
Map<String, dynamic>? _leer(String path) {
  final f = File(path);
  if (!f.existsSync()) return null;
  return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
}

void main() {
  final desa = _leer('config/desa.json');
  final prueba = _leer('config/prueba.json');
  final faltaDesa =
      desa == null ||
          '${desa['API_USUARIO'] ?? ''}'.isEmpty ||
          '${desa['API_CLAVE'] ?? ''}'.isEmpty
      ? 'Completa API_USUARIO y API_CLAVE en config/desa.json'
      : null;

  ApiTaller apiTaller() => ApiTaller(
    baseUrl: desa!['API_BASE_URL'] as String,
    usuarioApi: desa['API_USUARIO'] as String,
    claveApi: desa['API_CLAVE'] as String,
    api: ApiClient(),
  );

  ApiAuthRepository repo([ApiTaller? api]) => ApiAuthRepository(
    baseUrl: desa!['API_BASE_URL'] as String,
    usuarioApi: desa['API_USUARIO'] as String,
    claveApi: desa['API_CLAVE'] as String,
    apiTaller: api ?? apiTaller(),
  );

  test('paso 1: token de servicio', () async {
    final token = await repo().tokenServicio();
    expect(token, isNotEmpty);
    // ignore: avoid_print
    print('Paso 1 OK: token obtenido (${token.length} caracteres).');
  }, skip: faltaDesa);

  test(
    'login completo con usuario del taller',
    () async {
      final s = await repo().login(
        prueba!['usuario'] as String,
        prueba['clave'] as String,
        Subsidiaria.ecuador,
      );
      expect(s.token, isNotEmpty);
      // ignore: avoid_print
      print(
        'Login OK → nombre: ${s.nombre} | rol: ${s.rol} | '
        'taller: ${s.taller} | pantallas: ${s.pantallas}',
      );
    },
    skip:
        faltaDesa ??
        (prueba == null ? 'Crea config/prueba.json para esta prueba' : null),
  );

  test(
    'spec 002: ConsultaRecepcion con la sesión del login',
    () async {
      final api = apiTaller();
      final s = await repo(api).login(
        prueba!['usuario'] as String,
        prueba['clave'] as String,
        Subsidiaria.ecuador,
      );
      final ordenes = await ApiTallerRepository(
        api: api,
        sesion: () => s,
      ).searchOrders(os: prueba['orden'] as String);
      expect(ordenes, isNotEmpty);
      // Solo datos no sensibles: nada de clientes ni tokens.
      // ignore: avoid_print
      print(
        'ConsultaRecepcion OK → ${ordenes.length} orden(es): '
        '${ordenes.map((o) => '${o.os} / ${o.ordenTrabajo}').join(', ')}',
      );
    },
    skip:
        faltaDesa ??
        (prueba == null || '${prueba['orden'] ?? ''}'.isEmpty
            ? 'Agrega "orden" en config/prueba.json para esta prueba'
            : null),
  );
}
