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

/// Spec 006 v2 · SC-004: prueba REAL de `POST /GuardartecnicoAsignadoSysHunter`
/// con el mismo código que el botón *Grabar* (`guardarAsignacion`). ESCRIBE en
/// Desa: ejecutar solo con una OS de prueba acordada.
///
///   `ASIG_OS=1025141883 ASIG_OT=OT0000172422 ASIG_TECNICO=2402 \`
///   `ASIG_USUARIO=1617 flutter test test/live/asignacion_guardar_live_test.dart`
///
/// `ASIG_OT=TODAS` guarda todas las O/T de la OS; `ASIG_TECNICO=0` = SIN
/// ASIGNAR (para revertir). `ASIG_FUERA_TALLER=S` marca Fuera Taller.
Map<String, dynamic>? _leer(String path) {
  final f = File(path);
  if (!f.existsSync()) return null;
  return jsonDecode(f.readAsStringSync()) as Map<String, dynamic>;
}

void main() {
  final desa = _leer('config/desa.json');
  final env = Platform.environment;
  final os = env['ASIG_OS'] ?? '';
  final ot = env['ASIG_OT'] ?? '';
  final tecnico = env['ASIG_TECNICO'] ?? '';
  final usuario = env['ASIG_USUARIO'] ?? '';
  final skip = desa == null
      ? 'Falta config/desa.json'
      : [os, ot, tecnico, usuario].any((v) => v.isEmpty)
      ? 'Define ASIG_OS, ASIG_OT, ASIG_TECNICO y ASIG_USUARIO (prueba autorizada)'
      : null;

  test(
    'GuardartecnicoAsignadoSysHunter: guarda y se ve al recargar',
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
          usuarioNet: env['ASIG_USUARIO_NET'] ?? '',
        ),
      );

      String estado(WorkOrder w) =>
          '${w.ot}: ${w.tecnico.code.isEmpty ? 'SIN ASIGNAR' : '${w.tecnico.code} ${w.tecnico.name}'}'
          ' · FT=${w.fueraTaller ? 'S' : 'N'} FC=${w.fueraCiudad ? 'S' : 'N'}';

      final antes = await repo.fetchAsignacion(os: os);
      final ots = ot.toUpperCase() == 'TODAS'
          ? antes
          : antes.where((w) => w.ot == ot).toList();
      expect(ots, isNotEmpty, reason: '$ot no está en la OS $os');
      // ignore: avoid_print
      print('ANTES\n  ${ots.map(estado).join('\n  ')}');

      final t = tecnico == '0'
          ? Technician.sinAsignar
          : Technician(code: tecnico, name: tecnico);
      final fueraTaller = env['ASIG_FUERA_TALLER'] == 'S';
      for (final w in ots) {
        final m = await repo.guardarAsignacion(
          w,
          tecnico: t,
          fueraTaller: fueraTaller,
          fueraCiudad: false,
        );
        // ignore: avoid_print
        print('GUARDADO ${w.ot}: $m');
      }

      final despues = {
        for (final w in await repo.fetchAsignacion(os: os)) w.ot: w,
      };
      // ignore: avoid_print
      print(
        'DESPUÉS\n  ${ots.map((w) => estado(despues[w.ot]!)).join('\n  ')}',
      );
      for (final w in ots) {
        expect(despues[w.ot]!.tecnico.code, t.code, reason: w.ot);
        expect(despues[w.ot]!.fueraTaller, t.code.isNotEmpty && fueraTaller);
      }
    },
    skip: skip,
    timeout: const Timeout(Duration(minutes: 3)),
  );
}
