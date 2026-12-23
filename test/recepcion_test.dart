import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:app_taller_lt/models/reception_models.dart';
import 'package:app_taller_lt/models/session_models.dart';
import 'package:app_taller_lt/models/subsidiaria.dart';
import 'package:app_taller_lt/repositories/api_auth_repository.dart';
import 'package:app_taller_lt/repositories/api_client.dart';
import 'package:app_taller_lt/repositories/api_taller.dart';
import 'package:app_taller_lt/repositories/api_taller_repository.dart';
import 'package:app_taller_lt/repositories/circuit_breaker.dart';
import 'package:app_taller_lt/repositories/mock_taller_repository.dart';
import 'package:app_taller_lt/repositories/recepcion_mapper.dart';
import 'package:app_taller_lt/repositories/token_servicio.dart';

/// Pruebas de la spec 002-recepcion-api. Datos ficticios (NFR-002).

const _base = 'https://hunterapi.hunter.com.ec:9444/ApiTallerDesa';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// JWT sin firma válida (la app no la verifica): solo importa `exp`.
String _jwt({DateTime? exp, String jti = 'a'}) {
  String b64(Map<String, Object> m) =>
      base64Url.encode(utf8.encode(jsonEncode(m))).replaceAll('=', '');
  return [
    b64({'alg': 'HS256', 'typ': 'JWT'}),
    b64({
      'sub': 'SERVICIO',
      'jti': jti,
      if (exp != null) 'exp': exp.millisecondsSinceEpoch ~/ 1000,
    }),
    'firma',
  ].join('.');
}

/// Respuesta de LoginTaller con la forma real (camelCase) y datos ficticios.
Map<String, Object> _loginTaller({String usuarioId = '5001'}) => {
  'respuesta': [
    {
      'codigo': '1',
      'nombre': 'USUARIO DE PRUEBA',
      'usuarioId': usuarioId,
      'mensaje': 'CORRECTO',
      'super': 'T',
      'taller': '13',
      'convenio': 'N',
      'usuarioNet': '2402',
      'celular': '0990000000',
      'campoNuevo': 'X1',
    },
  ],
};

/// Una fila de ConsultaRecepcion con la forma real y datos ficticios.
Map<String, Object> _fila({String os = 'OS1099000001'}) => {
  'idOrdenTrabajo': '100001',
  'idOrdenServicio': '200001',
  'ordenservicio': os,
  'ordenTrabajo': 'OT0000100001',
  'estadoOT': 'V - VENTAS',
  'sucursal': 'Guayaquil',
  'sucursalid': '5',
  'idCliente': '300001',
  'identificacion': '0900000001',
  'cliente': 'CLIENTE DE PRUEBA S.A.',
  'direccion': 'AV. PRINCIPAL 123',
  'correo': 'cliente@ejemplo.com',
  'telefono': '+593900000001',
  'idVehiculo': '400001',
  'vehiculo':
      'PLC.:ABC-1234 MOT.:MOT123 CHA.:CHA123 MAR.:KIA TIP.:SEDAN '
      'MOD.:RIO R LX AC 1.4 4P 4X2 TM COL.',
  'motor': 'MOT123',
  'chasis': 'CHA123',
  'placa': 'ABC-1234',
  'color': 'BLANCO',
  'marca': 'KIA',
  'modelo': 'RIO R LX AC 1.4 4P 4X2 TM',
  'version': '481',
  'anioVehiculo': '2017',
  'idTaller': '10',
  'Taller': 'GUAYAQUIL VERNAZA',
  'ciudad': 'Guayaquil',
  'comentarioOS': 'ABC-1234 CLIENTE PRUEBA',
  'observacion': '',
  'idtecnico': '',
  'tecnico': '',
  'fueraCiudad': false,
  'fueraTaller': false,
  'tipoTrabajo': 'IHL - VENT HUNTER RASTREO DISPOSITIVO',
  'producto': 'LOJ - LOJACK',
  'consideracion': '',
  'codigoVehiculo': '400001',
  'empresa': 'CARSEG',
  'empresaid': '001',
  'lugar': 'Guayaquil, 19 OCTUBRE 2026',
  'categoria': '',
  'item': 'VENT HUNTER RASTREO DISPOSITIVO',
  'fecha': '19 OCTUBRE 2026',
  'auditoria': '[TABLET].[19/10/2026].[16:34:43:642]',
  'familia': 'HU',
};

UserSession _sesion({String usuarioId = '5001'}) => UserSession(
  token: 't',
  usuario: 'prueba',
  nombre: 'USUARIO DE PRUEBA',
  rol: 'T',
  pantallas: RolePermissions.pantallasDe('T')!,
  subsidiaria: Subsidiaria.ecuador,
  usuarioId: usuarioId,
);

/// Servidor simulado: /Login entrega tokens [tokens] en orden (el último se
/// repite) y cada ruta extra se resuelve con [rutas].
class _Servidor {
  _Servidor({
    List<String>? tokens,
    Map<String, FutureOr<http.Response> Function(http.Request)>? rutas,
  }) : _tokens = tokens ?? [_jwt(exp: DateTime.now().add(_hora))],
       _rutas = rutas ?? {};

  static const _hora = Duration(hours: 1);

  final List<String> _tokens;
  final Map<String, FutureOr<http.Response> Function(http.Request)> _rutas;
  final log = <http.Request>[];
  int logins = 0;

  List<http.Request> llamadasA(String ruta) =>
      log.where((r) => r.url.path.endsWith('/$ruta')).toList();

  late final client = MockClient((req) async {
    log.add(req);
    if (req.url.path.endsWith('/Login')) {
      final t = _tokens[logins < _tokens.length ? logins : _tokens.length - 1];
      logins++;
      return _json({'usuario': 'svc', 'token': t});
    }
    for (final e in _rutas.entries) {
      if (req.url.path.endsWith('/${e.key}')) return e.value(req);
    }
    return http.Response('', 404);
  });

  ApiTaller apiTaller({DateTime Function()? clock}) => ApiTaller(
    baseUrl: '$_base/',
    usuarioApi: 'svc',
    claveApi: 'svc-pass',
    api: ApiClient(client: client),
    clock: clock,
  );
}

void main() {
  // ---------------------------------------------------------------- HU-1
  group('HU-1 · Sesión global con todos los campos de LoginTaller', () {
    test(
      'guarda todos los campos y permite leer cualquiera con dato()',
      () async {
        final srv = _Servidor(
          rutas: {'LoginTaller': (_) => _json(_loginTaller())},
        );
        final repo = ApiAuthRepository(
          baseUrl: _base,
          usuarioApi: 'svc',
          claveApi: 'svc-pass',
          apiTaller: srv.apiTaller(),
        );

        final s = await repo.login('prueba', 'x', Subsidiaria.ecuador);

        expect(s.codigo, '1');
        expect(s.mensaje, 'CORRECTO');
        expect(s.nombre, 'USUARIO DE PRUEBA');
        expect(s.usuarioId, '5001');
        expect(s.rol, 'T');
        expect(s.taller, '13');
        expect(s.convenio, 'N');
        expect(s.usuarioNet, '2402');
        expect(s.celular, '0990000000');
        expect(s.subsidiaria, Subsidiaria.ecuador);
        // Campo que el modelo no conoce: igual se puede leer.
        expect(s.dato('campoNuevo'), 'X1');
        expect(s.dato('CAMPONUEVO'), 'X1', reason: 'sin distinguir mayúsculas');
        expect(s.dato('noExiste'), '');
      },
    );

    test(
      'usuarioId "1161.0" se normaliza a "1161" para las peticiones',
      () async {
        final srv = _Servidor(
          rutas: {
            'LoginTaller': (_) => _json(_loginTaller(usuarioId: '1161.0')),
          },
        );
        final repo = ApiAuthRepository(
          baseUrl: _base,
          usuarioApi: 'svc',
          claveApi: 'svc-pass',
          apiTaller: srv.apiTaller(),
        );
        final s = await repo.login('prueba', 'x', Subsidiaria.ecuador);
        expect(s.usuarioId, '1161');
        expect(
          s.dato('usuarioId'),
          '1161.0',
          reason: 'el dato crudo se conserva',
        );
      },
    );
  });

  // ---------------------------------------------------------------- HU-2
  group('HU-2 · TokenServicio (caché y renovación)', () {
    test(
      'lee el vencimiento (exp) del JWT; null si no es JWT o no trae exp',
      () {
        final exp = DateTime.utc(2026, 10, 19, 18);
        expect(TokenServicio.vencimiento(_jwt(exp: exp)), exp);
        expect(TokenServicio.vencimiento(_jwt()), isNull);
        expect(TokenServicio.vencimiento('no-es-jwt'), isNull);
        expect(TokenServicio.vencimiento('a.%%%.c'), isNull);
      },
    );

    test('reutiliza el token vigente: un solo POST /Login', () async {
      final srv = _Servidor();
      final tokens = srv.apiTaller().tokens;
      final t1 = await tokens.obtener();
      final t2 = await tokens.obtener();
      expect(t1, t2);
      expect(srv.logins, 1);
    });

    test('renueva si vence en menos de 60 s', () async {
      var ahora = DateTime(2026, 10, 19, 12);
      final srv = _Servidor(
        tokens: [
          _jwt(exp: DateTime(2026, 10, 19, 13), jti: '1'),
          _jwt(exp: DateTime(2026, 10, 19, 14), jti: '2'),
        ],
      );
      final tokens = srv.apiTaller(clock: () => ahora).tokens;

      final t1 = await tokens.obtener();
      ahora = DateTime(2026, 10, 19, 12, 58); // faltan 2 min: sigue vigente
      expect(await tokens.obtener(), t1);
      expect(srv.logins, 1);

      ahora = DateTime(2026, 10, 19, 12, 59, 30); // faltan 30 s: renueva
      final t2 = await tokens.obtener();
      expect(t2, isNot(t1));
      expect(srv.logins, 2);
    });

    test('token sin exp se reutiliza hasta invalidarlo', () async {
      final srv = _Servidor(tokens: ['opaco-1', 'opaco-2']);
      final tokens = srv.apiTaller().tokens;
      expect(await tokens.obtener(), 'opaco-1');
      expect(await tokens.obtener(), 'opaco-1');
      tokens.invalidar();
      expect(await tokens.obtener(), 'opaco-2');
      expect(srv.logins, 2);
    });

    test('peticiones simultáneas comparten una sola renovación', () async {
      final srv = _Servidor();
      final tokens = srv.apiTaller().tokens;
      final r = await Future.wait([
        tokens.obtener(),
        tokens.obtener(),
        tokens.obtener(),
      ]);
      expect(r.toSet(), hasLength(1));
      expect(srv.logins, 1);
    });

    test('el login reutiliza el token en caché', () async {
      final srv = _Servidor(
        rutas: {'LoginTaller': (_) => _json(_loginTaller())},
      );
      final repo = ApiAuthRepository(
        baseUrl: _base,
        usuarioApi: 'svc',
        claveApi: 'svc-pass',
        apiTaller: srv.apiTaller(),
      );
      await repo.login('prueba', 'x', Subsidiaria.ecuador);
      await repo.login('prueba', 'x', Subsidiaria.ecuador);
      expect(srv.logins, 1);
      expect(srv.llamadasA('LoginTaller'), hasLength(2));
    });

    test('error HTTP en /Login = error de servicio', () async {
      final api = ApiTaller(
        baseUrl: _base,
        usuarioApi: 'svc',
        claveApi: 'svc-pass',
        api: ApiClient(client: MockClient((_) async => http.Response('', 500))),
      );
      await expectLater(
        api.tokens.obtener(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            contains('no pudo autenticarse con el servicio'),
          ),
        ),
      );
    });
  });

  group('HU-2 · ApiTaller (Bearer y reintento ante 401)', () {
    test(
      'envía el Bearer en caché y decodifica JSON servido como string',
      () async {
        final srv = _Servidor(
          tokens: ['tok-1'],
          rutas: {
            'Eco': (_) => _json(jsonEncode({'ok': true})),
          },
        );
        final api = srv.apiTaller();
        final data = await api.get('Eco', {'a': '1'});
        expect(data, {'ok': true});
        final req = srv.llamadasA('Eco').single;
        expect(req.headers['Authorization'], 'Bearer tok-1');
        expect(req.url.toString(), '$_base/Eco?a=1');
      },
    );

    test('ante 401 renueva el token y reintenta UNA vez', () async {
      final srv = _Servidor(
        tokens: ['viejo', 'nuevo'],
        rutas: {
          'Eco': (r) => r.headers['Authorization'] == 'Bearer nuevo'
              ? _json({'ok': true})
              : http.Response('', 401),
        },
      );
      final data = await srv.apiTaller().get('Eco', const {});
      expect(data, {'ok': true});
      expect(srv.logins, 2);
      expect(srv.llamadasA('Eco'), hasLength(2));
    });

    test('si vuelve a dar 401 no reintenta más', () async {
      final srv = _Servidor(
        tokens: ['t1', 't2', 't3'],
        rutas: {'Eco': (_) => http.Response('', 401)},
      );
      await expectLater(
        srv.apiTaller().get('Eco', const {}),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 401)),
      );
      expect(srv.llamadasA('Eco'), hasLength(2));
      expect(srv.logins, 2);
    });

    test(
      'cerrar sesión invalida el token: el siguiente pide uno nuevo',
      () async {
        final srv = _Servidor(
          tokens: ['t1', 't2'],
          rutas: {'Eco': (_) => _json({})},
        );
        final api = srv.apiTaller();
        await api.get('Eco', const {});
        api.tokens.invalidar();
        await api.get('Eco', const {});
        expect(srv.llamadasA('Eco').map((r) => r.headers['Authorization']), [
          'Bearer t1',
          'Bearer t2',
        ]);
      },
    );
  });

  // ---------------------------------------------------------------- HU-3
  group('HU-3 · Mapeo de ConsultaRecepcion → ServiceOrder', () {
    test('mapea todos los campos de la pantalla', () {
      final o = RecepcionMapper.orden(_fila());
      expect(o.os, 'OS1099000001');
      expect(o.osNumber, '1099000001');
      expect(o.producto, 'LOJ - LOJACK');
      expect(o.lugarFecha, 'Guayaquil, 19 OCTUBRE 2026');
      expect(o.fecha, DateTime(2026, 10, 19));
      expect(o.client.name, 'CLIENTE DE PRUEBA S.A.');
      expect(o.client.ruc, '0900000001');
      expect(o.client.direccion, 'AV. PRINCIPAL 123');
      expect(o.client.telefono, '+593900000001');
      expect(o.client.email, 'cliente@ejemplo.com');
      expect(o.vehicle.placa, 'ABC-1234');
      expect(o.vehicle.motor, 'MOT123');
      expect(o.vehicle.chasis, 'CHA123');
      expect(o.vehicle.marca, 'KIA');
      expect(o.vehicle.tipo, 'SEDAN');
      expect(o.vehicle.modelo, 'RIO R LX AC 1.4 4P 4X2 TM');
      expect(o.vehicle.color, 'BLANCO');
      expect(o.vehicle.comentario, 'ABC-1234 CLIENTE PRUEBA');
      expect(o.vehicle.cv, '400001');
    });

    test('guarda los ids para los siguientes pasos', () {
      final o = RecepcionMapper.orden(_fila());
      expect(o.idOrdenServicio, '200001');
      expect(o.idOrdenTrabajo, '100001');
      expect(o.ordenTrabajo, 'OT0000100001');
      expect(o.estadoOT, 'V - VENTAS');
      expect(o.idCliente, '300001');
      expect(o.idVehiculo, '400001');
      expect(o.idTaller, '10');
      expect(o.taller, 'GUAYAQUIL VERNAZA');
      expect(o.tipoTrabajo, 'IHL - VENT HUNTER RASTREO DISPOSITIVO');
      expect(o.item, 'VENT HUNTER RASTREO DISPOSITIVO');
      expect(o.anio, '2017');
    });

    test('lista: results, JSON como string, vacío y formatos inesperados', () {
      expect(
        RecepcionMapper.lista({
          'results': [_fila()],
        }),
        hasLength(1),
      );
      expect(
        RecepcionMapper.lista(
          jsonEncode({
            'Results': [_fila(), _fila()],
          }),
        ),
        hasLength(2),
      );
      expect(RecepcionMapper.lista({'results': []}), isEmpty);
      expect(RecepcionMapper.lista(null), isEmpty);
      expect(RecepcionMapper.lista('no es json'), isEmpty);
      expect(RecepcionMapper.lista({'otro': 1}), isEmpty);
    });

    test('campos faltantes no rompen el mapeo', () {
      final o = RecepcionMapper.orden({'ordenservicio': 'OS1'});
      expect(o.os, 'OS1');
      expect(o.client.name, '');
      expect(o.vehicle.tipo, '');
    });

    test('fecha en texto con meses en español', () {
      expect(RecepcionMapper.fecha('19 OCTUBRE 2026'), DateTime(2026, 10, 19));
      expect(RecepcionMapper.fecha('1 enero 2027'), DateTime(2027, 1, 1));
      expect(RecepcionMapper.fecha('3 SETIEMBRE 2026'), DateTime(2026, 9, 3));
      expect(RecepcionMapper.fecha(''), isNull);
      expect(RecepcionMapper.fecha('32 FOO 2026'), isNull);
    });

    test('tipo de vehículo desde el resumen "vehiculo"', () {
      expect(
        RecepcionMapper.tipo('PLC.:X MAR.:KIA TIP.:SEDAN MOD.:RIO COL.'),
        'SEDAN',
      );
      expect(RecepcionMapper.tipo('TIP.:CAMION DOBLE MOD.:X'), 'CAMION DOBLE');
      expect(RecepcionMapper.tipo('MAR.:KIA MOD.:RIO'), '');
    });
  });

  group('HU-3 · ApiTallerRepository.searchOrders', () {
    late _Servidor srv;
    UserSession? sesion;

    ApiTallerRepository repo() =>
        ApiTallerRepository(api: srv.apiTaller(), sesion: () => sesion);

    setUp(() {
      sesion = _sesion();
      srv = _Servidor(
        rutas: {
          'ConsultaRecepcion': (_) => _json({
            'results': [_fila()],
          }),
        },
      );
    });

    test(
      'busca por OS: usuario y subsidiaria salen de la sesión global',
      () async {
        final r = await repo().searchOrders(os: '1099000001');
        expect(r.single.os, 'OS1099000001');
        final req = srv.llamadasA('ConsultaRecepcion').single;
        expect(req.method, 'GET');
        expect(req.url.queryParameters, {
          'usuario': '5001',
          'orden': '1099000001',
          'subsidiaria': '2',
        });
        expect(req.headers['Authorization'], startsWith('Bearer '));
      },
    );

    test('OS escrita con prefijo: se envían solo los dígitos', () async {
      await repo().searchOrders(os: ' os1099000001 ');
      expect(
        srv.llamadasA('ConsultaRecepcion').single.url.queryParameters['orden'],
        '1099000001',
      );
    });

    test(
      'envía solo los criterios con valor (placa e identificación)',
      () async {
        await repo().searchOrders(
          placa: ' abc-1234 ',
          identificacion: '0900000001',
        );
        expect(srv.llamadasA('ConsultaRecepcion').single.url.queryParameters, {
          'usuario': '5001',
          'placa': 'ABC-1234',
          'identificacion': '0900000001',
          'subsidiaria': '2',
        });
      },
    );

    test('sin criterios no llama al API', () async {
      expect(await repo().searchOrders(), isEmpty);
      expect(srv.log, isEmpty);
    });

    test('results vacío = sin coincidencias', () async {
      srv = _Servidor(
        rutas: {
          'ConsultaRecepcion': (_) => _json({'results': []}),
        },
      );
      expect(await repo().searchOrders(os: '1'), isEmpty);
    });

    test('sin sesión: avisa y no llama al API', () async {
      sesion = null;
      await expectLater(
        repo().searchOrders(os: '1'),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Tu sesión terminó. Vuelve a iniciar sesión.',
          ),
        ),
      );
      expect(srv.log, isEmpty);
    });

    test('error del servidor se propaga como ApiException', () async {
      srv = _Servidor(
        rutas: {'ConsultaRecepcion': (_) => http.Response('', 500)},
      );
      await expectLater(
        repo().searchOrders(os: '1'),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 500)),
      );
    });

    test('con API la Recepción exige criterio; con datos de ejemplo no', () {
      expect(repo().recepcionRequiereCriterio, isTrue);
      expect(const MockTallerRepository().recepcionRequiereCriterio, isFalse);
    });

    test(
      'el resto de operaciones siguen con datos de ejemplo (FR-011)',
      () async {
        final tecnicos = await repo().fetchTecnicos();
        expect(tecnicos, isNotEmpty);
        final todas = await repo().fetchAllOrders();
        expect(todas, isA<List<ServiceOrder>>());
        expect(srv.log, isEmpty);
      },
    );
  });

  group('Circuit breaker compartido (FR-007 de la spec 001; NFR-003)', () {
    late DateTime ahora;
    late CircuitBreaker cb;
    late int llamadasRecepcion;
    late ApiTaller api;

    setUp(() {
      ahora = DateTime(2026, 10, 19, 12);
      cb = CircuitBreaker(clock: () => ahora); // 3 fallos → abierto 30 s
      llamadasRecepcion = 0;
      api = ApiTaller(
        baseUrl: _base,
        usuarioApi: 'svc',
        claveApi: 'svc-pass',
        api: ApiClient(
          breaker: cb,
          client: MockClient((req) async {
            if (req.url.path.endsWith('/Login')) {
              return _json({'token': 'tok'});
            }
            if (req.url.path.endsWith('/LoginTaller')) {
              return _json(_loginTaller());
            }
            llamadasRecepcion++;
            return http.Response('', 503);
          }),
        ),
      );
    });

    ApiTallerRepository repo() =>
        ApiTallerRepository(api: api, sesion: () => _sesion());

    test(
      '3 fallos de ConsultaRecepcion abren el circuito: la 4.ª no sale a la red',
      () async {
        for (var i = 0; i < 3; i++) {
          await expectLater(
            repo().searchOrders(os: '1'),
            throwsA(
              isA<ApiException>().having((e) => e.statusCode, 'status', 503),
            ),
          );
        }
        expect(cb.state, CircuitState.open);

        await expectLater(
          repo().searchOrders(os: '1'),
          throwsA(
            isA<ApiException>().having(
              (e) => e.message,
              'message',
              contains('no está disponible'),
            ),
          ),
        );
        expect(
          llamadasRecepcion,
          3,
          reason: 'con el circuito abierto no se llama',
        );
      },
    );

    test(
      'el circuito abierto por Recepción también protege el login',
      () async {
        for (var i = 0; i < 3; i++) {
          await expectLater(repo().searchOrders(os: '1'), throwsA(anything));
        }
        final auth = ApiAuthRepository(
          baseUrl: _base,
          usuarioApi: 'svc',
          claveApi: 'svc-pass',
          apiTaller: api,
        );
        await expectLater(
          auth.login('prueba', 'x', Subsidiaria.ecuador),
          throwsA(
            isA<AuthException>().having(
              (e) => e.message,
              'message',
              contains('no está disponible'),
            ),
          ),
        );
      },
    );

    test('tras 30 s deja pasar una prueba y, si responde, se cierra', () async {
      for (var i = 0; i < 3; i++) {
        await expectLater(repo().searchOrders(os: '1'), throwsA(anything));
      }
      ahora = ahora.add(const Duration(seconds: 31));
      expect(cb.state, CircuitState.halfOpen);
      final auth = ApiAuthRepository(
        baseUrl: _base,
        usuarioApi: 'svc',
        claveApi: 'svc-pass',
        apiTaller: api,
      );
      await auth.login('prueba', 'x', Subsidiaria.ecuador);
      expect(cb.state, CircuitState.closed);
    });

    test('un 401 (token vencido) no cuenta como fallo del circuito', () async {
      var n = 0;
      final api401 = ApiTaller(
        baseUrl: _base,
        usuarioApi: 'svc',
        claveApi: 'svc-pass',
        api: ApiClient(
          breaker: cb,
          client: MockClient((req) async {
            if (req.url.path.endsWith('/Login')) {
              return _json({'token': 'tok-${n++}'});
            }
            return http.Response('', 401);
          }),
        ),
      );
      for (var i = 0; i < 3; i++) {
        await expectLater(api401.get('Eco', const {}), throwsA(anything));
      }
      expect(cb.state, CircuitState.closed);
    });
  });
}
