import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:app_taller_lt/models/session_models.dart';
import 'package:app_taller_lt/models/subsidiaria.dart';
import 'package:app_taller_lt/repositories/api_auth_repository.dart';
import 'package:app_taller_lt/repositories/api_client.dart';
import 'package:app_taller_lt/repositories/circuit_breaker.dart';
import 'package:app_taller_lt/repositories/mock_auth_repository.dart';
import 'package:app_taller_lt/screens/app_sections.dart';

const _base = 'https://hunterapi.hunter.com.ec:9444/ApiTallerDesa';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

Map<String, String?> _dto({
  String? codigo = '1',
  String? nombre = 'Juan Pérez',
  String? usuarioId = '123',
  String? mensaje = '',
  String? superRol = 'T',
  String? taller = 'MATRIZ',
}) => {
  'Codigo': codigo,
  'Nombre': nombre,
  'UsuarioId': usuarioId,
  'Mensaje': mensaje,
  'Super': superRol,
  'Taller': taller,
  'Convenio': null,
};

/// Servidor simulado de ApiTaller: /Login y /LoginTaller.
ApiAuthRepository _repo({
  required Future<http.Response> Function(http.Request req) loginTaller,
  Future<http.Response> Function(http.Request req)? login,
  List<http.Request>? log,
  String usuarioApi = 'svc',
  String claveApi = 'svc-pass',
}) {
  final client = MockClient((req) async {
    log?.add(req);
    if (req.url.path.endsWith('/Login')) {
      return login != null
          ? login(req)
          : _json({'Usuario': 'svc', 'Token': 'tok-123'});
    }
    if (req.url.path.endsWith('/LoginTaller')) return loginTaller(req);
    return http.Response('', 404);
  });
  return ApiAuthRepository(
    baseUrl: '$_base/',
    usuarioApi: usuarioApi,
    claveApi: claveApi,
    api: ApiClient(client: client),
  );
}

void main() {
  group('Subsidiaria', () {
    test('ids confirmados: EC 2, CO 4, PE 3, CL 5', () {
      expect(
        {for (final s in Subsidiaria.todas) s.nombre: s.codigo},
        {'Ecuador': '2', 'Colombia': '4', 'Perú': '3', 'Chile': '5'},
      );
      expect(Subsidiaria.todas.every((s) => s.habilitada), isTrue);
    });
  });

  group('RolePermissions', () {
    test('mapa de roles de LoginTaller', () {
      List<String> ids(String rol) => AppSections.forIds(
        RolePermissions.pantallasDe(rol)!,
      ).map((s) => s.id).toList();

      const todas = ['recepcion', 'asignacion', 'chequeo', 'calidad', 'salida'];
      expect(ids('S'), todas);
      expect(ids('V'), todas);
      expect(ids('R'), ['recepcion']); // 'turno' aún no existe en la app
      expect(ids('t'), ['recepcion', 'chequeo']);
      expect(RolePermissions.pantallasDe('X'), isNull);
    });
  });

  group('AppSections.forIds', () {
    test('respeta el orden del flujo e ignora ids desconocidos', () {
      final ids = AppSections.forIds([
        'chequeo',
        ' Recepcion ',
        'salida',
        'reportes',
      ]).map((s) => s.id);
      expect(ids, ['recepcion', 'chequeo', 'salida']);
    });
  });

  group('MockAuthRepository', () {
    const repo = MockAuthRepository();

    test('tecnico (T) ve Recepción y Chequeo', () async {
      final s = await repo.login('tecnico', '1234', Subsidiaria.ecuador);
      expect(s.rol, 'T');
      expect(AppSections.forIds(s.pantallas).map((e) => e.id), [
        'recepcion',
        'chequeo',
      ]);
    });

    test('clave incorrecta', () {
      expect(
        repo.login('admin', 'x', Subsidiaria.ecuador),
        throwsA(isA<AuthException>()),
      );
    });
  });

  group('ApiAuthRepository (2 pasos)', () {
    test('obtiene token y luego valida al usuario con Bearer', () async {
      final log = <http.Request>[];
      final repo = _repo(
        log: log,
        loginTaller: (_) async => _json({
          'respuesta': [_dto()],
        }),
      );

      final s = await repo.login(' jperez ', 'clave ñ&?', Subsidiaria.ecuador);

      expect(log, hasLength(2));
      final paso1 = log[0];
      expect(paso1.method, 'POST');
      expect(paso1.url.toString(), '$_base/Login');
      expect(jsonDecode(paso1.body), {
        'usuarioAPI': 'svc',
        'passAPI': 'svc-pass',
      });
      expect(paso1.headers['Authorization'], isNull);

      final paso2 = log[1];
      expect(paso2.method, 'GET');
      expect(paso2.url.path, '/ApiTallerDesa/LoginTaller');
      expect(paso2.url.queryParameters, {
        'usuario': 'jperez',
        'password': 'clave ñ&?',
        'subsidiaria': '2',
      });
      expect(paso2.headers['Authorization'], 'Bearer tok-123');

      expect(s.token, 'tok-123');
      expect(s.nombre, 'Juan Pérez');
      expect(s.rol, 'T');
      expect(s.usuarioId, '123');
      expect(s.taller, 'MATRIZ');
      expect(s.pantallas, RolePermissions.pantallasDe('T'));
    });

    test(
      'envía el id de la subsidiaria elegida y la guarda en la sesión',
      () async {
        final log = <http.Request>[];
        final repo = _repo(
          log: log,
          loginTaller: (_) async => _json({
            'respuesta': [_dto()],
          }),
        );
        const otra = Subsidiaria(codigo: '7', nombre: 'Prueba', bandera: '🏳️');
        final s = await repo.login('jperez', 'x', otra);
        expect(log.last.url.queryParameters['subsidiaria'], '7');
        expect(s.subsidiaria, otra);
      },
    );

    test('subsidiaria sin id: avisa y no llama al API', () {
      final log = <http.Request>[];
      final repo = _repo(
        log: log,
        loginTaller: (_) async => fail('no debe llamarse'),
      );
      expect(
        repo.login(
          'a',
          'b',
          const Subsidiaria(codigo: '', nombre: 'Colombia', bandera: '🇨🇴'),
        ),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            'La subsidiaria Colombia aún no está habilitada.',
          ),
        ),
      );
      expect(log, isEmpty);
    });

    test('acepta campos en camelCase y JSON como string', () async {
      final repo = _repo(
        login: (_) async => _json(jsonEncode({'token': 'tok-xyz'})),
        loginTaller: (_) async => _json({
          'respuesta': [
            {'codigo': '1', 'nombre': 'Ana', 'usuarioId': '9', 'super': 's'},
          ],
        }),
      );
      final s = await repo.login('ana', 'x', Subsidiaria.ecuador);
      expect(s.token, 'tok-xyz');
      expect(s.rol, 'S');
    });

    test('respuesta vacía = credenciales incorrectas', () {
      final repo = _repo(loginTaller: (_) async => _json({'respuesta': []}));
      expect(
        repo.login('a', 'b', Subsidiaria.ecuador),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            'Usuario o contraseña incorrectos',
          ),
        ),
      );
    });

    test('respuesta REAL de Desa: usuario válido (HALAY, rol T)', () async {
      final repo = _repo(
        loginTaller: (_) async => _json({
          'respuesta': [
            {
              'codigo': '1',
              'nombre': 'HECTOR ALAY C.',
              'usuarioId': '1161.0',
              'mensaje': 'CORRECTO',
              'super': 'T',
              'taller': '13',
              'convenio': 'N',
            },
          ],
        }),
      );
      final s = await repo.login('HALAY', 'x', Subsidiaria.ecuador);
      expect(s.nombre, 'HECTOR ALAY C.');
      expect(s.rol, 'T');
      expect(s.taller, '13');
      expect(AppSections.forIds(s.pantallas).map((e) => e.id), [
        'recepcion',
        'chequeo',
      ]);
    });

    test('ids con decimales ("2650.0", Desa 05/11/2026) llegan enteros', () async {
      final repo = _repo(
        loginTaller: (_) async => _json({
          'respuesta': [
            {
              'codigo': '1',
              'nombre': 'PABLO  NAVARRETE  A.',
              'usuarioId': '1617.0',
              'mensaje': 'CORRECTO',
              'super': 'S',
              'taller': '13.0',
              'convenio': 'N',
              'usuarioNet': '2650.0',
            },
          ],
        }),
      );
      final s = await repo.login('PNAVAR', 'x', Subsidiaria.ecuador);
      expect(s.usuarioId, '1617');
      expect(s.usuarioNet, '2650');
      expect(s.taller, '13');
    });

    test('respuesta REAL de Desa: usuario incorrecto (codigo -1)', () {
      final repo = _repo(
        loginTaller: (_) async => _json({
          'respuesta': [
            {
              'codigo': '-1',
              'nombre': '',
              'usuarioId': '0.0',
              'mensaje': 'USUARIO INCORRECTO',
              'super': 'N',
              'taller': '0',
              'convenio': 'N',
            },
          ],
        }),
      );
      expect(
        repo.login('NO_EXISTE', 'x', Subsidiaria.ecuador),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            'USUARIO INCORRECTO',
          ),
        ),
      );
    });

    test('usuario identificado con rol desconocido', () {
      final repo = _repo(
        loginTaller: (_) async => _json({
          'respuesta': [_dto(superRol: 'X')],
        }),
      );
      expect(
        repo.login('a', 'b', Subsidiaria.ecuador),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            'Tu usuario no tiene un rol válido para la app',
          ),
        ),
      );
    });

    test('credenciales de servicio inválidas (ApiTaller responde 500)', () {
      final repo = _repo(
        login: (_) async => http.Response('', 500),
        loginTaller: (_) async => fail('no debe llamarse'),
      );
      expect(
        repo.login('a', 'b', Subsidiaria.ecuador),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            contains('no pudo autenticarse con el servicio'),
          ),
        ),
      );
    });

    test('sin credenciales de servicio configuradas no llama al API', () {
      final log = <http.Request>[];
      final repo = _repo(
        log: log,
        usuarioApi: '',
        loginTaller: (_) async => fail('no debe llamarse'),
      );
      expect(
        repo.login('a', 'b', Subsidiaria.ecuador),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            contains('config/desa.json'),
          ),
        ),
      );
      expect(log, isEmpty);
    });

    test('sin conexión', () {
      final repo = _repo(
        login: (_) async => throw http.ClientException('down'),
        loginTaller: (_) async => fail('no debe llamarse'),
      );
      expect(
        repo.login('a', 'b', Subsidiaria.ecuador),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            'No se pudo conectar con el servidor.',
          ),
        ),
      );
    });
  });

  group('ApiClient', () {
    test('rechaza http:// fuera de debug', () {
      final api = ApiClient(
        client: MockClient((_) async => http.Response('{}', 200)),
        allowInsecure: false,
      );
      expect(
        api.get(Uri.parse('http://servidor/x')),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'La URL del servicio debe usar HTTPS.',
          ),
        ),
      );
    });

    test('envía el token de la sesión y decodifica UTF-8', () async {
      late http.BaseRequest recibido;
      final api = ApiClient(
        client: MockClient((req) async {
          recibido = req;
          return http.Response.bytes(
            utf8.encode('{"taller": "Matriz Guayaquil – Norte"}'),
            200,
          );
        }),
        tokenProvider: () => 'abc',
      );
      final data = await api.get(Uri.parse('https://servidor/talleres'));
      expect(recibido.headers['Authorization'], 'Bearer abc');
      expect(data, {'taller': 'Matriz Guayaquil – Norte'});
    });

    test('un token explícito reemplaza al de la sesión', () async {
      late http.BaseRequest recibido;
      final api = ApiClient(
        client: MockClient((req) async {
          recibido = req;
          return http.Response('{}', 200);
        }),
        tokenProvider: () => 'sesion',
      );
      await api.get(Uri.parse('https://servidor/x'), token: 'explicito');
      expect(recibido.headers['Authorization'], 'Bearer explicito');
    });
  });
  group('CircuitBreaker', () {
    late DateTime ahora;
    late CircuitBreaker cb;
    late int llamadas;
    late int status;
    late ApiClient api;
    final url = Uri.parse('https://servidor/x');

    setUp(() {
      ahora = DateTime(2026, 10, 15, 10);
      cb = CircuitBreaker(
        failureThreshold: 3,
        openDuration: const Duration(seconds: 30),
        clock: () => ahora,
      );
      llamadas = 0;
      status = 500;
      api = ApiClient(
        breaker: cb,
        client: MockClient((_) async {
          llamadas++;
          return http.Response('{}', status);
        }),
      );
    });

    Future<void> fallar() =>
        expectLater(api.get(url), throwsA(isA<ApiException>()));

    test('se abre tras 3 fallos y responde sin ir a la red', () async {
      await fallar();
      await fallar();
      expect(cb.state, CircuitState.closed);
      await fallar();
      expect(cb.state, CircuitState.open);

      await expectLater(
        api.get(url),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'El servicio no está disponible. Intenta de nuevo en 30 s.',
          ),
        ),
      );
      expect(llamadas, 3, reason: 'con el circuito abierto no sale a la red');
    });

    test(
      'tras la espera deja pasar una prueba y se cierra si funciona',
      () async {
        for (var i = 0; i < 3; i++) {
          await fallar();
        }
        ahora = ahora.add(const Duration(seconds: 30));
        expect(cb.state, CircuitState.halfOpen);

        status = 200;
        await api.get(url);
        expect(cb.state, CircuitState.closed);
        expect(llamadas, 4);
      },
    );

    test('si la prueba falla vuelve a abrirse', () async {
      for (var i = 0; i < 3; i++) {
        await fallar();
      }
      ahora = ahora.add(const Duration(seconds: 31));
      await fallar();
      expect(cb.state, CircuitState.open);
      expect(cb.retryIn, const Duration(seconds: 30));
    });

    test(
      'los 4xx no abren el circuito y un éxito reinicia la cuenta',
      () async {
        await fallar();
        await fallar();
        status = 401;
        await fallar();
        expect(cb.state, CircuitState.closed);
        status = 500;
        await fallar();
        await fallar();
        expect(
          cb.state,
          CircuitState.closed,
          reason: 'el 401 reinició la cuenta',
        );
      },
    );

    test('errores de red también cuentan', () async {
      final cbRed = CircuitBreaker(failureThreshold: 2, clock: () => ahora);
      final apiRed = ApiClient(
        breaker: cbRed,
        client: MockClient((_) async => throw http.ClientException('down')),
      );
      for (var i = 0; i < 2; i++) {
        await expectLater(apiRed.get(url), throwsA(isA<ApiException>()));
      }
      expect(cbRed.state, CircuitState.open);
    });

    test('en el login, el circuito abierto se muestra al usuario', () async {
      final cbLogin = CircuitBreaker(failureThreshold: 1, clock: () => ahora);
      final repo = ApiAuthRepository(
        baseUrl: _base,
        usuarioApi: 'svc',
        claveApi: 'svc-pass',
        api: ApiClient(
          breaker: cbLogin,
          client: MockClient((_) async => http.Response('', 503)),
        ),
      );
      await expectLater(
        repo.login('a', 'b', Subsidiaria.ecuador),
        throwsA(isA<AuthException>()),
      );
      await expectLater(
        repo.login('a', 'b', Subsidiaria.ecuador),
        throwsA(
          isA<AuthException>().having(
            (e) => e.message,
            'message',
            contains('no está disponible'),
          ),
        ),
      );
    });
  });
}
