@Tags(['live'])
library;

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:app_taller_lt/models/session_models.dart';
import 'package:app_taller_lt/models/subsidiaria.dart';
import 'package:app_taller_lt/models/workshop_models.dart';
import 'package:app_taller_lt/repositories/api_client.dart';
import 'package:app_taller_lt/repositories/api_taller.dart';
import 'package:app_taller_lt/repositories/api_taller_repository.dart';

/// Spec 008: prueba REAL (solo lectura) del formulario de Chequeo contra
/// ApiTaller Desa con OS1025141883 / OT0000172421 (29/10/2026). Otra orden:
/// `CHQ_ID_OS=idOrdenServicio CHQ_OT=OT…`.
Map<String, dynamic>? _leer(String path) {
  final f = File(path);
  if (!f.existsSync()) return null;
  return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
}

void main() {
  final desa = _leer('config/desa.json');
  final env = Platform.environment;

  test(
    'fetchDetalleChequeo contra Desa',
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
          nombre: 'PRUEBA',
          rol: 'S',
          pantallas: RolePermissions.pantallasDe('S')!,
          subsidiaria: Subsidiaria.ecuador,
          usuarioId: '1617',
        ),
      );
      final w = WorkOrder(
        ot: env['CHQ_OT'] ?? 'OT0000172421',
        os: '',
        tipoTrabajo: '',
        productos: '',
        concesionario: '',
        idOrdenServicio: env['CHQ_ID_OS'] ?? '3454477',
      );

      final reloj = Stopwatch()..start();
      final d = await repo.fetchDetalleChequeo(w);
      // ignore: avoid_print
      print(
        'RESUMEN (${reloj.elapsedMilliseconds} ms)\n'
        '  Vehículo: ${d.orden.vehicle.marca} ${d.orden.vehicle.modelo} '
        '${d.orden.anio} ${d.orden.vehicle.color}\n'
        '  O/T: ${d.trabajo?.ot} · ${d.trabajo?.estado} · '
        'dispositivo ${d.trabajo?.dispositivo}\n'
        '  Servicios: ${d.servicios.map((s) => s.name).join(', ')}\n'
        '  Dispositivos: ${d.dispositivos.map((i) => i.descripcion).join(', ')}\n'
        '  Dispositivo elegido: ${d.dispositivo?.dispositivo} '
        '(serie ${d.dispositivo?.serie})\n'
        '  Estados dispositivo: ${d.estadosDispositivo.length} · '
        'estados orden: ${d.estadosOrden.join(', ')}\n'
        '  Incidencias: ${d.incidencias.length}',
      );
      expect(d.orden.vehicle.marca, isNotEmpty);
      expect(d.trabajo, isNotNull);
      expect(d.servicios, isNotEmpty);
      expect(d.estadosDispositivo, isNotEmpty);
      expect(d.estadosOrden, isNotEmpty);
    },
    skip: desa == null ? 'Falta config/desa.json' : null,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
