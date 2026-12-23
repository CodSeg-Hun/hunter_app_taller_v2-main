import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:app_taller_lt/models/session_models.dart';
import 'package:app_taller_lt/models/subsidiaria.dart';
import 'package:app_taller_lt/repositories/api_client.dart';
import 'package:app_taller_lt/repositories/api_taller.dart';
import 'package:app_taller_lt/repositories/api_taller_repository.dart';
import 'package:app_taller_lt/repositories/chequeo_mapper.dart';
import 'package:app_taller_lt/repositories/mock_taller_repository.dart';

/// Pruebas de la spec 007-chequeo-consultas (solo consulta). Datos ficticios
/// con la forma real de Desa (27/10/2026).

const _base = 'https://hunterapi.hunter.com.ec:9444/ApiTallerDesa';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Una fila con la forma de ConsultaSupervisor (se asume igual en
/// ConsultaData, pregunta abierta 3).
Map<String, Object> _fila({
  String os = 'OS1099000001',
  String ot = 'OT0000100001',
  String idtecnico = '2650',
  String tecnico = 'TECNICO DE PRUEBA',
}) => {
  'idOrdenServicio': '200001',
  'ordenservicio': os,
  'identificacion': '0900000001',
  'cliente': 'CLIENTE DE PRUEBA S.A.',
  'idOrdenTrabajo': '100001',
  'ordenTrabajo': ot,
  'tipoTrabajo': '001 - INST. DISPOSITIVO',
  'vehiculo': 'PLC.:ABC-1234 MOT.:MOT123 CHA.:CHA123 MAR.:KIA TIP.:SEDAN COL.',
  'producto': 'IHL - VENT HUNTER RASTREO DISPOSITIVO',
  'idtecnico': idtecnico,
  'tecnico': tecnico,
  'fueraCiudad': 'N',
  'fueraTaller': 'N',
  'comentario': 'FLOTA 04',
  'concesionario': '9980000000006 SIN CONCESIONARIOS',
};

Map<String, Object> _combo(List<(String, String)> items) => {
  'respuesta': [
    for (final (c, d) in items) {'codigo': c, 'descripcion': d},
  ],
};

UserSession _sesion({String rol = 'S', String usuarioNet = '2650'}) =>
    UserSession(
      token: 't',
      usuario: 'usuario',
      nombre: 'USUARIO DE PRUEBA',
      rol: rol,
      pantallas: RolePermissions.pantallasDe(rol)!,
      subsidiaria: Subsidiaria.ecuador,
      usuarioId: '5001',
      taller: '13',
      usuarioNet: usuarioNet,
    );

void main() {
  group('HU-2 · Parámetros de ConsultaData', () {
    Map<String, String> p({String os = '', String tecnico = '2650'}) =>
        ChequeoMapper.parametros(
          usuario: '5001',
          subsidiaria: '2',
          tecnico: tecnico,
          os: os,
          desde: DateTime(2026, 10, 1),
          hasta: DateTime(2026, 10, 27),
        );

    test('todos los filtros y fechas dd/MM/yyyy', () {
      expect(p(os: '1025141913'), {
        'fechaini': '01/10/2026',
        'fechafin': '27/10/2026',
        'tecnico': '2650',
        'ordenServicio': '1025141913',
        'usuario': '5001',
        'subsidiaria': '2',
      });
    });

    test('OS solo con dígitos, como la app Android (sin "OS")', () {
      expect(p(os: 'OS1025141913')['ordenServicio'], '1025141913');
    });

    test('sin número de OS se envía "0"', () {
      expect(p()['ordenServicio'], '0');
    });

    test('técnico "0" = todos', () {
      expect(p(tecnico: '0')['tecnico'], '0');
    });

    test('sin fecha final se usa la inicial', () {
      final q = ChequeoMapper.parametros(
        usuario: '5001',
        subsidiaria: '2',
        tecnico: '0',
        desde: DateTime(2026, 10, 19),
      );
      expect(q['fechafin'], '19/10/2026');
    });
  });

  group('HU-1 · Filtro Técnico por rol', () {
    final combo = ChequeoMapper.tecnicos(
      _combo([
        ('2558', 'ANGIE VELEZ '),
        ('2650', 'NAVARRETE ANCHUNDIA PABLO ANDR'),
        ('0', 'TODOS LOS TECNICOS'),
      ]),
    );

    test('combo: "TODOS LOS TECNICOS" primero y nombres recortados', () {
      expect(combo.map((t) => t.code), ['0', '2558', '2650']);
      expect(combo[1].name, 'ANGIE VELEZ');
    });

    test('supervisor: por defecto él mismo (UsuarioNet)', () {
      expect(ChequeoMapper.tecnicoPorDefecto(combo, '2650').code, '2650');
    });

    test('supervisor que no está en el combo: TODOS', () {
      expect(ChequeoMapper.tecnicoPorDefecto(combo, '9999').code, '0');
      expect(ChequeoMapper.tecnicoPorDefecto(combo, '').code, '0');
    });

    test('técnico: solo él, con su UsuarioNet', () {
      final t = ChequeoMapper.propio(_sesion(rol: 'T'));
      expect(t.code, '2650');
      expect(t.name, 'USUARIO DE PRUEBA');
    });

    test('roles: S y V eligen técnico; T no', () {
      expect(_sesion(rol: 'S').esSupervisor, isTrue);
      expect(_sesion(rol: 'V').esSupervisor, isTrue);
      expect(_sesion(rol: 'T').esSupervisor, isFalse);
    });
  });

  group('HU-3 · Catálogo de Novedades', () {
    test('conserva los códigos aunque se repita la descripción', () {
      final n = ChequeoMapper.novedades({
        'results': [
          {'codigo': '0', 'descripcion': 'Ninguna'},
          {'codigo': '13', 'descripcion': 'No alcanzo el tiempo'},
          {'codigo': '1', 'descripcion': 'Ninguna'},
        ],
      });
      expect(n.map((x) => x.codigo), ['0', '13', '1']);
      expect(n.map((x) => x.descripcion).toSet(), {
        'Ninguna',
        'No alcanzo el tiempo',
      });
    });

    test('JSON como string y formato inesperado', () {
      expect(
        ChequeoMapper.novedades(
          '{"results":[{"codigo":"5","descripcion":"En taller"}]}',
        ).single.codigo,
        '5',
      );
      expect(ChequeoMapper.novedades({'results': 'x'}), isEmpty);
      expect(ChequeoMapper.novedades(null), isEmpty);
    });
  });

  group('Pantallas originales con O/T del API', () {
    test('O/Servicio armada con cliente y vehículo de la fila', () {
      final w = ChequeoMapper.lista({
        'results': [_fila()],
      }).single;
      final o = ChequeoMapper.ordenDesdeOt(w);
      expect(o.os, 'OS1099000001');
      expect(o.client.name, 'CLIENTE DE PRUEBA S.A.');
      expect(o.client.ruc, '0900000001');
      expect(o.vehicle.placa, 'ABC-1234');
      expect(o.vehicle.motor, 'MOT123');
      expect(o.vehicle.chasis, 'CHA123');
      expect(o.vehicle.marca, 'KIA');
      expect(o.vehicle.tipo, 'SEDAN');
      expect(o.vehicle.color, '');
      expect(o.ordenTrabajo, 'OT0000100001');
    });

    test('vehículo real de Desa con modelo de varias palabras', () {
      final w = ChequeoMapper.lista({
        'results': [
          {
            ..._fila(),
            'vehiculo': 'PLC.:MBC-4020 MOT.:QR25121294L CHA.:JN1JBAT32FFW001575 '
                'MAR.:NISSAN TIP.:JEEP MOD.:XTRAIL SENSE 2 ROW AC 2.5 5P',
          },
        ],
      }).single;
      final v = ChequeoMapper.ordenDesdeOt(w).vehicle;
      expect(v.placa, 'MBC-4020');
      expect(v.marca, 'NISSAN');
      expect(v.tipo, 'JEEP');
      expect(v.modelo, 'XTRAIL SENSE 2 ROW AC 2.5 5P');
    });
  });

  group('ApiTallerRepository · Chequeo', () {
    late List<http.Request> log;
    late Map<String, http.Response Function()> rutas;
    UserSession? sesion;

    ApiTallerRepository repo() {
      final client = MockClient((req) async {
        log.add(req);
        if (req.url.path.endsWith('/Login')) {
          return _json({'usuario': 'svc', 'token': 'tok'});
        }
        for (final e in rutas.entries) {
          if (req.url.path.endsWith('/${e.key}')) return e.value();
        }
        return http.Response('', 404);
      });
      return ApiTallerRepository(
        api: ApiTaller(
          baseUrl: _base,
          usuarioApi: 'svc',
          claveApi: 'svc-pass',
          api: ApiClient(client: client),
        ),
        sesion: () => sesion,
      );
    }

    List<http.Request> llamadasA(String ruta) =>
        log.where((r) => r.url.path.endsWith('/$ruta')).toList();

    setUp(() {
      log = [];
      sesion = _sesion();
      rutas = {
        'ConsultaData': () => _json({
          'results': [_fila()],
        }),
        'ConsultatecnicoAsignar': () =>
            _json(_combo([('2650', 'TECNICO'), ('0', 'TODOS LOS TECNICOS')])),
        'ConsultasGeneralesNetsuite': () => _json({
          'results': [
            {'codigo': '0', 'descripcion': 'Ninguna'},
          ],
        }),
      };
    });

    test('Chequeos: ConsultaData con usuario y subsidiaria de la sesión',
        () async {
      final r = await repo().fetchChequeos(
        tecnico: '2650',
        os: '1099000001',
        desde: DateTime(2026, 10, 19),
        hasta: DateTime(2026, 10, 19),
      );
      expect(r.single.ot, 'OT0000100001');
      expect(r.single.tecnico.code, '2650');
      expect(r.single.cliente, 'CLIENTE DE PRUEBA S.A.');
      final req = llamadasA('ConsultaData').single;
      expect(req.method, 'GET');
      expect(req.url.queryParameters, {
        'fechaini': '19/10/2026',
        'fechafin': '19/10/2026',
        'tecnico': '2650',
        'ordenServicio': '1099000001',
        'usuario': '5001',
        'subsidiaria': '2',
      });
      expect(req.headers['Authorization'], 'Bearer tok');
    });

    test('Chequeos: técnico vacío no se consulta (no es "todos")', () async {
      await expectLater(
        repo().fetchChequeos(tecnico: ''),
        throwsA(isA<ApiException>()),
      );
      expect(llamadasA('ConsultaData'), isEmpty);
    });

    test('filtro Técnico: opción 2', () async {
      final t = await repo().fetchTecnicosChequeo();
      expect(t.first.code, '0');
      expect(llamadasA('ConsultatecnicoAsignar').single.url.queryParameters, {
        'opcion': '2',
        'usuario': '5001',
        'subsidiaria': '2',
      });
    });

    test('Novedades: ConsultasGeneralesNetsuite opcionWs=6', () async {
      final n = await repo().fetchNovedadesChequeo();
      expect(n.single.descripcion, 'Ninguna');
      expect(
        llamadasA('ConsultasGeneralesNetsuite').single.url.queryParameters,
        {'opcionWs': '6', 'subsidiaria': '2'},
      );
    });

    test('sin sesión: avisa y no llama al API', () async {
      sesion = null;
      await expectLater(
        repo().fetchChequeos(tecnico: '0'),
        throwsA(isA<ApiException>()),
      );
      await expectLater(
        repo().fetchNovedadesChequeo(),
        throwsA(isA<ApiException>()),
      );
      expect(log, isEmpty);
    });

    test('error del servidor se propaga como ApiException', () async {
      rutas['ConsultaData'] = () => http.Response('', 500);
      await expectLater(
        repo().fetchChequeos(tecnico: '0'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 500)),
      );
    });
  });

  group('Modo demo', () {
    test('Chequeos de ejemplo con cliente y vehículo', () async {
      final r = await const MockTallerRepository().fetchChequeos(tecnico: '0');
      expect(r, isNotEmpty);
      expect(r.first.cliente, isNotEmpty);
    });

    test('combos de ejemplo: TODOS primero y novedades con código', () async {
      const m = MockTallerRepository();
      expect((await m.fetchTecnicosChequeo()).first.code, '0');
      final n = await m.fetchNovedadesChequeo();
      expect(n, isNotEmpty);
      expect(n.map((x) => x.codigo).toSet().length, n.length);
    });
  });
}
