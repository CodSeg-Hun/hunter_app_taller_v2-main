import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:app_taller_lt/repositories/api_client.dart';
import 'package:app_taller_lt/repositories/api_taller.dart';
import 'package:app_taller_lt/repositories/api_taller_repository.dart';
import 'package:app_taller_lt/repositories/mock_taller_repository.dart';

/// Spec 005: contrato de `POST /ImagentoServerRecepcion` y timeout por foto.
/// La lógica de la cola (orden, reintentos, límite, persistencia) está en
/// `cola_envios_test.dart`. Datos ficticios; sin servidor real.

const _base = 'https://hunterapi.hunter.com.ec:9444/ApiTallerDesa';

/// Respuesta real: arreglo JSON serializado como texto.
http.Response _respuestaFoto({
  String codigo = '1',
  String mensaje = 'Imagen guardada en el servidor',
}) => http.Response.bytes(
  utf8.encode(
    jsonEncode(
      jsonEncode([
        {'cODIGO': codigo, 'mENSAJE': mensaje, 'rUTA': '', 'sTRIMAGEN': ''},
      ]),
    ),
  ),
  200,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

void main() {
  group('ApiTallerRepository.enviarFoto (contrato)', () {
    late List<http.Request> log;
    late FutureOr<http.Response> Function(http.Request) responder;

    ApiTallerRepository repo() => ApiTallerRepository(
      api: ApiTaller(
        baseUrl: _base,
        usuarioApi: 'svc',
        claveApi: 'svc-pass',
        api: ApiClient(
          client: MockClient((req) async {
            log.add(req);
            if (req.url.path.endsWith('/Login')) {
              return http.Response(jsonEncode({'token': 'tok'}), 200);
            }
            return responder(req);
          }),
        ),
      ),
      // La foto NO depende de la sesión (se reanuda con la app recién abierta).
      sesion: () => null,
    );

    Future<void> enviar({
      int secuencial = 1,
      String base64 = 'AA==',
      String comentario = '',
    }) => repo().enviarFoto(
      orden: '200001',
      usuario: '5001',
      subsidiaria: '2',
      secuencial: secuencial,
      base64: base64,
      comentario: comentario,
    );

    List<http.Request> envios() => log
        .where((r) => r.url.path.endsWith('/ImagentoServerRecepcion'))
        .toList();

    setUp(() {
      log = [];
      responder = (_) => _respuestaFoto();
    });

    test(
      'POST JSON con orden, usuario, base64, origen REC, secuencial y subsidiaria',
      () async {
        final b64 = base64Encode([3, 3, 3]);
        await enviar(secuencial: 2, base64: b64);

        final req = envios().single;
        expect(req.method, 'POST');
        expect(req.url.toString(), '$_base/ImagentoServerRecepcion');
        expect(req.headers['Authorization'], 'Bearer tok');
        expect(req.headers['Content-Type'], contains('application/json'));
        expect(jsonDecode(req.body), {
          'orden': '200001',
          'usuario': '5001',
          'archivobit': b64,
          'origen': 'REC',
          'secuencial': '2',
          'subsidiaria': '2',
        });
      },
    );

    test('comentario opcional: con texto va en "comentario"', () async {
      await enviar(comentario: 'Rayón en la puerta');
      expect(
        jsonDecode(envios().single.body)['comentario'],
        'Rayón en la puerta',
      );
    });

    test('sin comentario: el campo no se envía (cuerpo como antes)', () async {
      await enviar();
      expect(
        (jsonDecode(envios().single.body) as Map).containsKey('comentario'),
        isFalse,
      );
    });

    test('funciona sin sesión activa (datos guardados con el envío)', () async {
      await enviar();
      expect(envios(), hasLength(1));
    });

    test('el base64 viaja sin codificar para URL (+ y / literales)', () async {
      final b64 = base64Encode([0xFB, 0xFF, 0xBF]); // "+/+/"
      expect(b64, contains('+'));
      await enviar(base64: b64);
      expect(jsonDecode(envios().single.body)['archivobit'], b64);
    });

    test('cODIGO distinto de "1" es error con su mENSAJE', () async {
      responder = (_) =>
          _respuestaFoto(codigo: '-1', mensaje: 'ORDEN NO EXISTE');
      await expectLater(
        enviar(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'ORDEN NO EXISTE',
          ),
        ),
      );
    });

    test('respuesta sin confirmación (sin cODIGO) también es fallo', () async {
      responder = (_) => http.Response('OK', 200);
      await expectLater(
        enviar(),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'El servidor no confirmó la foto.',
          ),
        ),
      );
    });

    test('error HTTP se propaga', () async {
      responder = (_) => http.Response('', 500);
      await expectLater(
        enviar(),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 500)),
      );
    });

    test('demo (sin API): no envía nada', () async {
      await const MockTallerRepository().enviarFoto(
        orden: '1',
        usuario: '1',
        subsidiaria: '2',
        secuencial: 1,
        base64: 'AA==',
      );
    });
  });

  group('Timeout por llamada (HU-6)', () {
    test('ApiClient respeta un timeout propio, distinto de los 15 s', () async {
      final api = ApiClient(
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 300));
          return http.Response('{}', 200);
        }),
      );
      await expectLater(
        api.post(
          Uri.parse('$_base/x'),
          const {},
          timeout: const Duration(milliseconds: 50),
        ),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'El servidor no respondió. Intenta de nuevo.',
          ),
        ),
      );
    });

    test('timeout: NO es sinEnviar (pudo llegar al servidor)', () async {
      final api = ApiClient(
        client: MockClient((_) async {
          await Future<void>.delayed(const Duration(milliseconds: 300));
          return http.Response('{}', 200);
        }),
      );
      await expectLater(
        api.post(
          Uri.parse('$_base/x'),
          const {},
          timeout: const Duration(milliseconds: 50),
        ),
        throwsA(
          isA<ApiException>().having((e) => e.sinEnviar, 'sinEnviar', false),
        ),
      );
    });

    test('sin conexión: sinEnviar (no salió del teléfono)', () async {
      final api = ApiClient(
        client: MockClient((_) async => throw http.ClientException('sin red')),
      );
      await expectLater(
        api.get(Uri.parse('$_base/x')),
        throwsA(
          isA<ApiException>().having((e) => e.sinEnviar, 'sinEnviar', true),
        ),
      );
    });

    test('error 500: NO es sinEnviar', () async {
      final api = ApiClient(
        client: MockClient((_) async => http.Response('', 500)),
      );
      await expectLater(
        api.get(Uri.parse('$_base/x')),
        throwsA(
          isA<ApiException>().having((e) => e.sinEnviar, 'sinEnviar', false),
        ),
      );
    });

    test('las fotos usan 60 s; el guardado 90 s; el resto del API 15 s', () {
      expect(ApiTallerRepository.timeoutFoto, const Duration(seconds: 60));
      // Prueba en el A24 (21/10/2026): con las fotos ya en el servidor,
      // GuardaRecepcionNuevo tardó más de 15 s (genera PDF/correo).
      expect(ApiTallerRepository.timeoutGuardado, const Duration(seconds: 90));
      expect(ApiClient.timeout, const Duration(seconds: 15));
    });
  });
}
