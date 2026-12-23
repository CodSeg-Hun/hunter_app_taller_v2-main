import 'dart:async';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:app_taller_lt/models/photo_item.dart';
import 'package:app_taller_lt/models/reception_models.dart';
import 'package:app_taller_lt/models/session_models.dart';
import 'package:app_taller_lt/models/subsidiaria.dart';
import 'package:app_taller_lt/repositories/api_client.dart';
import 'package:app_taller_lt/repositories/mock_taller_repository.dart';
import 'package:app_taller_lt/repositories/recepcion_mapper.dart';
import 'package:app_taller_lt/state/envio_recepcion.dart';
import 'package:app_taller_lt/state/reception_form.dart';

/// Pruebas de la spec 005 v4: envío EN LÍNEA. Cada foto una vez, se esperan
/// todas las respuestas y luego se guarda; sin reintentos automáticos.

final _orden = RecepcionMapper.orden({
  'ordenservicio': 'OS1099000001',
  'idOrdenServicio': '200001',
});

final _sesion = UserSession(
  token: 't',
  usuario: 'prueba',
  nombre: 'USUARIO DE PRUEBA',
  rol: 'T',
  pantallas: RolePermissions.pantallasDe('T')!,
  subsidiaria: Subsidiaria.ecuador,
  usuarioId: '5001',
);

const _error500 = ApiException('Error del servidor (500).', statusCode: 500);
const _timeout = ApiException('El servidor no respondió. Intenta de nuevo.');
const _sinConexion = ApiException(
  'No se pudo conectar con el servidor.',
  sinEnviar: true,
);

class _Repo extends MockTallerRepository {
  final llamadas = <String>[];
  final fotos =
      <({String orden, String usuario, String subsidiaria, int secuencial})>[];
  final errorFoto = <int, ApiException>{};
  ApiException? errorGuardar;
  final bloqueo = <int, Completer<void>>{};

  /// Comentario enviado con cada foto, por secuencial.
  final comentarios = <int, String>{};

  /// Respuestas de ConsultaRecepcion, en orden: true = la OS aparece (sin
  /// recepción), false = ya no aparece, null = falla. Sin más: aparece.
  final consultas = <bool?>[];
  int verificaciones = 0;

  @override
  Future<List<ServiceOrder>> searchOrders({
    String placa = '',
    String identificacion = '',
    String os = '',
  }) async {
    verificaciones++;
    final r = consultas.isEmpty ? true : consultas.removeAt(0);
    if (r == null) throw _timeout;
    return r ? [_orden] : const [];
  }

  @override
  Future<void> enviarFoto({
    required String orden,
    required String usuario,
    required String subsidiaria,
    required int secuencial,
    required String base64,
    String comentario = '',
  }) async {
    llamadas.add('foto $secuencial');
    comentarios[secuencial] = comentario;
    await bloqueo[secuencial]?.future;
    final e = errorFoto[secuencial];
    if (e != null) throw e;
    fotos.add((
      orden: orden,
      usuario: usuario,
      subsidiaria: subsidiaria,
      secuencial: secuencial,
    ));
  }

  @override
  Future<String> guardarRecepcion(Map<String, String> dto) async {
    llamadas.add('guardar');
    final e = errorGuardar;
    if (e != null) throw e;
    return 'GRABADO';
  }

}

ReceptionForm _form(int fotos) {
  final f = ReceptionForm(_orden);
  for (var i = 1; i <= fotos; i++) {
    f.fotos.add(PhotoItem(bytes: Uint8List.fromList(List.filled(10 * i, i))));
  }
  return f;
}

void main() {
  late _Repo repo;
  late EnvioRecepcion envio;

  setUp(() {
    repo = _Repo();
    envio = EnvioRecepcion(repo: repo);
  });

  Future<ResultadoEnvio> enviar(ReceptionForm form) =>
      envio.enviar(form: form, dto: const {'orden': '200001'}, sesion: _sesion);

  group(
    'HU-1 · En línea: fotos una vez, todas las respuestas, luego guardar',
    () {
      test('orden y datos de la sesión', () async {
        final r = await enviar(_form(3));
        expect(repo.llamadas, ['foto 1', 'foto 2', 'foto 3', 'guardar']);
        expect(
          repo.fotos.map((f) => (f.orden, f.usuario, f.subsidiaria)).toSet(),
          {('200001', '5001', '2')},
        );
        expect(r.mensaje, 'GRABADO');
        expect(r.fotosOk, 3);
        expect(r.total, 3);
        expect(r.fallidas, isEmpty);
        expect(envio.pasos.map((p) => p.titulo), [
          'Verificando que la OS no tenga recepción',
          'Foto 1 de 3',
          'Foto 2 de 3',
          'Foto 3 de 3',
          'Guardando recepción',
        ]);
        expect(envio.pasos.every((p) => p.estado == EstadoPaso.ok), isTrue);
        expect(envio.avance, 1.0);
      });

      test('la animación avanza paso a paso', () async {
        repo.bloqueo[2] = Completer<void>();
        final f = enviar(_form(3));
        await Future<void>.delayed(Duration.zero);

        expect(envio.enviando, isTrue);
        expect(envio.pasos[0].estado, EstadoPaso.ok, reason: 'verificada');
        expect(envio.pasos[1].estado, EstadoPaso.ok);
        expect(envio.pasos[2].estado, EstadoPaso.enCurso);
        expect(envio.pasos[3].estado, EstadoPaso.espera);
        expect(envio.avance, 0.4, reason: '2 de 5 pasos');

        repo.bloqueo[2]!.complete();
        await f;
        expect(envio.enviando, isFalse);
      });

      test(
        'foto con error: NO se reintenta; se esperan las 3 y se guarda',
        () async {
          repo.errorFoto[2] = _error500;
          final r = await enviar(_form(3));

          expect(repo.llamadas, ['foto 1', 'foto 2', 'foto 3', 'guardar']);
          expect(r.fotosOk, 2);
          expect(r.fallidas.single.secuencial, 2);
          expect(r.fallidas.single.motivo, 'Error del servidor (500).');
          expect(envio.pasos[2].estado, EstadoPaso.error);
          expect(envio.pasos[4].estado, EstadoPaso.ok);
        },
      );

      test('un timeout cuenta como respuesta de error de esa foto', () async {
        repo.errorFoto[1] = _timeout;
        final r = await enviar(_form(2));
        expect(repo.llamadas, ['foto 1', 'foto 2', 'guardar']);
        expect(r.fallidas.single.secuencial, 1);
      });
    },
  );

  group('HU-2 · Error del guardado (sin reintento automático)', () {
    test('sin conexión: no se envió; lo dice claramente', () async {
      repo.errorGuardar = _sinConexion;
      await expectLater(
        enviar(_form(1)),
        throwsA(
          isA<ApiException>()
              .having(
                (e) => e.message,
                'message',
                'No se envió la recepción: sin conexión. Puedes volver a '
                    'enviarla.',
              )
              .having((e) => e.sinEnviar, 'sinEnviar', isTrue),
        ),
      );
      expect(envio.pasos.last.estado, EstadoPaso.error);
      expect(repo.llamadas.where((l) => l == 'guardar'), hasLength(1));
    });

    test('500 y la OS ya no aparece: quedó registrada (verificada)', () async {
      repo.errorGuardar = _error500;
      repo.consultas.addAll([true, false]);
      final r = await enviar(_form(1));
      expect(r.yaRegistrada, isFalse);
      expect(r.mensaje, startsWith('Recepción registrada (verificada'));
      expect(envio.pasos.last.estado, EstadoPaso.ok);
      expect(repo.verificaciones, 2, reason: 'antes y después del guardado');
      expect(repo.llamadas.where((l) => l == 'guardar'), hasLength(1));
    });

    test('500 y la OS sigue apareciendo: no se registró', () async {
      repo.errorGuardar = _error500;
      repo.consultas.addAll([true, true]);
      await expectLater(
        enviar(_form(1)),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'No se registró la recepción (Error del servidor (500).). '
                'Puedes volver a enviarla.',
          ),
        ),
      );
      expect(envio.pasos.last.estado, EstadoPaso.error);
    });

    test('500 y no se puede verificar: puede haberse registrado', () async {
      repo.errorGuardar = _error500;
      repo.consultas.addAll([true, null]);
      await expectLater(
        enviar(_form(1)),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            contains('puede haberse registrado'),
          ),
        ),
      );
      expect(repo.llamadas.where((l) => l == 'guardar'), hasLength(1));
    });

    test('reenvío manual: no repite las fotos confirmadas', () async {
      final form = _form(3);
      repo.errorFoto[2] = _error500;
      repo.errorGuardar = _sinConexion;
      await expectLater(enviar(form), throwsA(isA<ApiException>()));

      repo.errorFoto.clear();
      repo.errorGuardar = null;
      repo.llamadas.clear();
      final r = await enviar(form);
      expect(repo.llamadas, ['foto 2', 'guardar']);
      expect(r.fotosOk, 3);
      expect(envio.pasos[1].detalle, 'Ya enviada');
    });

    test('si cambian las fotos, se reenvían todas', () async {
      final form = _form(2);
      repo.errorGuardar = _sinConexion;
      await expectLater(enviar(form), throwsA(isA<ApiException>()));

      form.fotos.add(PhotoItem(bytes: Uint8List.fromList([9])));
      repo.errorGuardar = null;
      repo.llamadas.clear();
      await enviar(form);
      expect(repo.llamadas, ['foto 1', 'foto 2', 'foto 3', 'guardar']);
    });
  });

  group('Prevalidación: nunca dos recepciones de la misma OS', () {
    test('la OS ya tiene recepción: no envía fotos ni guarda', () async {
      repo.consultas.add(false);
      final r = await enviar(_form(3));
      expect(r.yaRegistrada, isTrue);
      expect(r.mensaje, contains('ya tiene una recepción registrada'));
      expect(repo.llamadas, isEmpty);
      expect(envio.pasos.first.estado, EstadoPaso.error);
      expect(envio.enviando, isFalse);
    });

    test('no se puede consultar: no se envía nada', () async {
      repo.consultas.add(null);
      await expectLater(
        enviar(_form(3)),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            contains('No se pudo verificar'),
          ),
        ),
      );
      expect(repo.llamadas, isEmpty);
    });

    test('reenviar tras un 500 que sí grabó: se bloquea', () async {
      final form = _form(2);
      repo.errorGuardar = _error500;
      repo.consultas.addAll([true, null]); // grabó, pero no se pudo verificar
      await expectLater(enviar(form), throwsA(isA<ApiException>()));

      repo.errorGuardar = null;
      repo.llamadas.clear();
      repo.consultas.add(false); // ahora ya no aparece
      final r = await enviar(form);
      expect(r.yaRegistrada, isTrue);
      expect(repo.llamadas, isEmpty, reason: 'no se vuelve a guardar');
    });
  });

  group('Manda la consulta: si devuelve la OS, se puede enviar', () {
    test('ya enviada antes, pero la consulta la devuelve: se envía', () async {
      await enviar(_form(1));
      repo.llamadas.clear();
      final r = await enviar(_form(1));
      expect(r.yaRegistrada, isFalse);
      expect(repo.llamadas, contains('guardar'),
          reason: 'p. ej. la recepción se eliminó en el sistema');
    });

    test('500 y la OS sigue en la consulta: se puede reenviar', () async {
      repo.errorGuardar = _error500;
      repo.consultas.addAll([true, true]);
      await expectLater(enviar(_form(1)), throwsA(isA<ApiException>()));

      repo.errorGuardar = null;
      repo.llamadas.clear();
      final r = await enviar(_form(1));
      expect(r.yaRegistrada, isFalse);
      expect(repo.llamadas, contains('guardar'));
    });

    test('500 y la OS ya no está: el siguiente envío no manda nada', () async {
      repo.errorGuardar = _error500;
      repo.consultas.addAll([true, false]);
      await enviar(_form(1));

      repo.llamadas.clear();
      repo.consultas.add(false);
      final r = await enviar(_form(1));
      expect(r.yaRegistrada, isTrue);
      expect(repo.llamadas, isEmpty);
    });
  });

  test('cada foto se envía con su comentario', () async {
    final form = _form(3);
    form.fotos[0].caption = ' Rayón puerta ';
    form.fotos[2].caption = 'Llanta baja';
    await enviar(form);
    expect(repo.comentarios, {1: 'Rayón puerta', 2: '', 3: 'Llanta baja'});
  });
}
