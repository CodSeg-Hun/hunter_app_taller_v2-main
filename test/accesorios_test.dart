import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:app_taller_lt/models/reception_models.dart';
import 'package:app_taller_lt/models/session_models.dart';
import 'package:app_taller_lt/models/subsidiaria.dart';
import 'package:app_taller_lt/repositories/accesorios_mapper.dart';
import 'package:app_taller_lt/repositories/api_client.dart';
import 'package:app_taller_lt/repositories/api_taller.dart';
import 'package:app_taller_lt/repositories/api_taller_repository.dart';
import 'package:app_taller_lt/repositories/mock_taller_repository.dart';
import 'package:app_taller_lt/repositories/recepcion_mapper.dart';
import 'package:app_taller_lt/repositories/taller_repository.dart';
import 'package:app_taller_lt/state/reception_form.dart';

/// Pruebas de la spec 003-recepcion-accesorios. Datos ficticios (NFR-002).

const _base = 'https://hunterapi.hunter.com.ec:9444/ApiTallerDesa';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Respuesta con la forma real de ConsultaAccesorio: filas ordenadas como
/// texto (A1, A11, A3 …), dos accesorios por fila.
const _respuesta = {
  'results': [
    {'A1': 'A1', 'A2': 'RADIO', 'A3': 'A2', 'A4': 'MANUAL CARRO'},
    {'A1': 'A11', 'A2': 'ENCEDEDOR', 'A3': 'A12', 'A4': 'CHICOTES'},
    {'A1': 'A3', 'A2': 'PARLANTES', 'A3': 'A4', 'A4': 'MANUAL RADIO'},
  ],
};

ServiceOrder _orden({
  String consideracion = 'CLIENTE PIDE REVISAR GPS',
  String observacion = 'NO DEBE USARSE',
}) => RecepcionMapper.orden({
  'ordenservicio': 'OS1099000001',
  'cliente': 'CLIENTE DE PRUEBA S.A.',
  'consideracion': consideracion,
  'observacion': observacion,
});

UserSession _sesion() => UserSession(
  token: 't',
  usuario: 'prueba',
  nombre: 'USUARIO DE PRUEBA',
  rol: 'T',
  pantallas: RolePermissions.pantallasDe('T')!,
  subsidiaria: Subsidiaria.ecuador,
  usuarioId: '5001',
);

/// Repositorio de ejemplo cuya respuesta de accesorios se controla en la prueba.
class _RepoAccesorios extends MockTallerRepository {
  _RepoAccesorios(this.respuesta);

  Future<List<Accessory>> Function() respuesta;
  int llamadas = 0;

  @override
  Future<List<Accessory>> fetchAccesorios(ServiceOrder order) {
    llamadas++;
    return respuesta();
  }
}

void main() {
  // ---------------------------------------------------------------- HU-1
  group('HU-1 · Novedad Comercial desde consideracion', () {
    test('ConsultaRecepcion.consideracion → ServiceOrder.consideracion', () {
      expect(_orden().consideracion, 'CLIENTE PIDE REVISAR GPS');
      expect(RecepcionMapper.orden({'ordenservicio': 'OS1'}).consideracion, '');
    });

    test('el formulario inicia con la consideracion (no la observacion)', () {
      expect(
        ReceptionForm(_orden()).novedadComercial,
        'CLIENTE PIDE REVISAR GPS',
      );
    });

    test('consideracion vacía = campo vacío aunque haya observacion', () {
      expect(ReceptionForm(_orden(consideracion: '')).novedadComercial, '');
    });
  });

  // ---------------------------------------------------------------- HU-2
  group('HU-2 · AccesoriosMapper', () {
    test(
      'cada fila aporta 2 accesorios; solo descripción; orden por código',
      () {
        final l = AccesoriosMapper.lista(_respuesta);
        expect(l.map((a) => a.name), [
          'RADIO',
          'MANUAL CARRO',
          'PARLANTES',
          'MANUAL RADIO',
          'ENCEDEDOR',
          'CHICOTES',
        ]);
        expect(l.map((a) => a.codigo), ['A1', 'A2', 'A3', 'A4', 'A11', 'A12']);
        expect(l.every((a) => !a.selected), isTrue);
      },
    );

    test('acepta JSON como string y "Results" con otra capitalización', () {
      expect(
        AccesoriosMapper.lista(jsonEncode({'Results': _respuesta['results']})),
        hasLength(6),
      );
    });

    test('omite pares sin descripción y códigos repetidos', () {
      final l = AccesoriosMapper.lista({
        'results': [
          {'A1': 'A1', 'A2': 'RADIO', 'A3': 'A2', 'A4': ''},
          {'A1': 'A1', 'A2': 'RADIO DUPLICADO', 'A3': 'A5', 'A4': ' GATA '},
          {'A1': '', 'A2': '', 'A3': '', 'A4': ''},
          'fila inválida',
        ],
      });
      expect(l.map((a) => a.name), ['RADIO', 'GATA']);
    });

    test('formatos inesperados = sin accesorios', () {
      expect(AccesoriosMapper.lista(null), isEmpty);
      expect(AccesoriosMapper.lista('no es json'), isEmpty);
      expect(AccesoriosMapper.lista({'results': []}), isEmpty);
      expect(AccesoriosMapper.lista({'otro': 1}), isEmpty);
    });

    test('código sin número se ordena al final, manteniendo el orden', () {
      final l = AccesoriosMapper.lista({
        'results': [
          {'A1': 'X', 'A2': 'SIN NUMERO', 'A3': 'A2', 'A4': 'DOS'},
          {'A1': 'A1', 'A2': 'UNO'},
        ],
      });
      expect(l.map((a) => a.name), ['UNO', 'DOS', 'SIN NUMERO']);
    });
  });

  group('HU-2 · ApiTallerRepository.fetchAccesorios', () {
    late List<http.Request> log;
    late http.Response Function(http.Request) responder;
    UserSession? sesion;

    ApiTallerRepository repo() => ApiTallerRepository(
      api: ApiTaller(
        baseUrl: _base,
        usuarioApi: 'svc',
        claveApi: 'svc-pass',
        api: ApiClient(
          client: MockClient((req) async {
            log.add(req);
            if (req.url.path.endsWith('/Login')) return _json({'token': 'tok'});
            return responder(req);
          }),
        ),
      ),
      sesion: () => sesion,
    );

    List<http.Request> consultas() =>
        log.where((r) => r.url.path.endsWith('/ConsultaAccesorio')).toList();

    setUp(() {
      log = [];
      sesion = _sesion();
      responder = (_) => _json(_respuesta);
    });

    test(
      'envía usuario, número de OS, opcion=20 y subsidiaria con Bearer',
      () async {
        final l = await repo().fetchAccesorios(_orden());
        expect(l, hasLength(6));
        final req = consultas().single;
        expect(req.method, 'GET');
        expect(req.url.queryParameters, {
          'usuario': '5001',
          'orden': '1099000001',
          'opcion': '20',
          'subsidiaria': '2',
        });
        expect(req.headers['Authorization'], 'Bearer tok');
      },
    );

    test('sin sesión: avisa y no llama al API', () async {
      sesion = null;
      await expectLater(
        repo().fetchAccesorios(_orden()),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'message',
            'Tu sesión terminó. Vuelve a iniciar sesión.',
          ),
        ),
      );
      expect(log, isEmpty);
    });

    test('error del servidor se propaga como ApiException', () async {
      responder = (_) => http.Response('', 500);
      await expectLater(
        repo().fetchAccesorios(_orden()),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 500)),
      );
    });

    test(
      'sin API: accesorios de ejemplo, instancias nuevas por orden',
      () async {
        const mock = MockTallerRepository();
        final a = await mock.fetchAccesorios(_orden());
        final b = await mock.fetchAccesorios(_orden());
        expect(a, isNotEmpty);
        expect(a.first.name, 'RADIO');
        a.first.selected = true;
        expect(b.first.selected, isFalse, reason: 'no comparten estado');
      },
    );
  });

  group('HU-2 · ReceptionForm.cargarAccesorios (estados)', () {
    test('carga: cargando → lista', () async {
      final repo = _RepoAccesorios(
        () async => AccesoriosMapper.lista(_respuesta),
      );
      final form = ReceptionForm(_orden());
      final f = form.cargarAccesorios(repo);
      expect(form.cargandoAccesorios, isTrue);
      await f;
      expect(form.cargandoAccesorios, isFalse);
      expect(form.errorAccesorios, isNull);
      expect(form.accesorios.map((a) => a.name).first, 'RADIO');
      expect(form.accesorios, hasLength(6));
    });

    test('error: guarda el mensaje y Reintentar vuelve a consultar', () async {
      var falla = true;
      final repo = _RepoAccesorios(() async {
        if (falla) {
          throw const ApiException('No se pudo conectar con el servidor.');
        }
        return AccesoriosMapper.lista(_respuesta);
      });
      final form = ReceptionForm(_orden());

      await form.cargarAccesorios(repo);
      expect(form.errorAccesorios, 'No se pudo conectar con el servidor.');
      expect(form.accesorios, isEmpty);
      expect(form.cargandoAccesorios, isFalse);

      falla = false;
      await form.cargarAccesorios(repo);
      expect(form.errorAccesorios, isNull);
      expect(form.accesorios, hasLength(6));
      expect(repo.llamadas, 2);
    });

    test('reintento no duplica accesorios', () async {
      final repo = _RepoAccesorios(
        () async => AccesoriosMapper.lista(_respuesta),
      );
      final form = ReceptionForm(_orden());
      await form.cargarAccesorios(repo);
      await form.cargarAccesorios(repo);
      expect(form.accesorios, hasLength(6));
    });

    test(
      'notifica a la pantalla y no falla si se cerró antes de responder',
      () async {
        final repo = _RepoAccesorios(
          () async => AccesoriosMapper.lista(_respuesta),
        );
        final form = ReceptionForm(_orden());
        var avisos = 0;
        form.addListener(() => avisos++);
        final f = form.cargarAccesorios(repo);
        form.dispose();
        await f; // no debe lanzar "used after being disposed"
        expect(avisos, 1, reason: 'solo el aviso de "cargando"');
      },
    );

    test(
      'seleccionar todo y conteo siguen funcionando con la lista del API',
      () async {
        final form = ReceptionForm(_orden());
        await form.cargarAccesorios(
          _RepoAccesorios(() async => AccesoriosMapper.lista(_respuesta)),
        );
        form.setAllAccessories(true);
        expect(form.accesoriosSeleccionados, 6);
      },
    );

    test('la interfaz exige fetchAccesorios a toda implementación', () {
      TallerRepository r = const MockTallerRepository();
      expect(r.fetchAccesorios, isA<Function>());
    });
  });
}
