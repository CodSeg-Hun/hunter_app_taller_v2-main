import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:app_taller_lt/models/photo_item.dart';
import 'package:app_taller_lt/models/reception_models.dart';
import 'package:app_taller_lt/models/session_models.dart';
import 'package:app_taller_lt/models/subsidiaria.dart';
import 'package:app_taller_lt/models/workshop_models.dart';
import 'package:app_taller_lt/repositories/api_client.dart';
import 'package:app_taller_lt/repositories/api_taller.dart';
import 'package:app_taller_lt/repositories/api_taller_repository.dart';
import 'package:app_taller_lt/repositories/app_repositories.dart';
import 'package:app_taller_lt/repositories/circuit_breaker.dart';
import 'package:app_taller_lt/repositories/mock_taller_repository.dart';
import 'package:app_taller_lt/repositories/recepcion_mapper.dart';
import 'package:app_taller_lt/repositories/taller_repository.dart';
import 'package:app_taller_lt/state/asignacion_state.dart';
import 'package:app_taller_lt/state/envio_recepcion.dart';
import 'package:app_taller_lt/state/reception_form.dart';

/// Auditoría `POST /ActualizarOrden` tras cada guardado. Datos ficticios.

const _base = 'https://hunterapi.hunter.com.ec:9444/ApiTallerDesa';

UserSession _sesion() => UserSession(
  token: 't',
  usuario: 'prueba',
  nombre: 'USUARIO DE PRUEBA',
  rol: 'T',
  pantallas: RolePermissions.pantallasDe('T')!,
  subsidiaria: Subsidiaria.ecuador,
  usuarioId: '5001',
);

typedef _Auditoria = ({EventoOrden evento, String ordenId, String orden});

/// Registra las auditorías; [errorGuardar] hace fallar los guardados.
class _Repo extends MockTallerRepository {
  final auditorias = <_Auditoria>[];
  ApiException? errorGuardar;

  /// O/Trabajo cuya asignación falla.
  final otConError = <String>{};

  /// Respuestas de ConsultaRecepcion, en orden: `true` = la OS sigue sin
  /// recepción. Sin más: sigue sin recepción.
  final consultas = <bool>[];

  @override
  Future<void> actualizarOrden(
    EventoOrden evento, {
    required String ordenId,
    required String orden,
  }) async => auditorias.add((evento: evento, ordenId: ordenId, orden: orden));

  @override
  Future<List<ServiceOrder>> searchOrders({
    String placa = '',
    String identificacion = '',
    String os = '',
  }) async => consultas.isEmpty || consultas.removeAt(0) ? [_orden] : const [];

  @override
  Future<void> enviarFoto({
    required String orden,
    required String usuario,
    required String subsidiaria,
    required int secuencial,
    required String base64,
    String comentario = '',
  }) async {}

  @override
  Future<String> guardarRecepcion(Map<String, String> dto) async {
    final e = errorGuardar;
    if (e != null) throw e;
    return 'GRABADO';
  }

  @override
  Future<String> guardarAsignacion(
    WorkOrder w, {
    required Technician tecnico,
    required bool fueraTaller,
    required bool fueraCiudad,
  }) async {
    if (otConError.contains(w.ot)) {
      throw const ApiException('Error del servidor (500).', statusCode: 500);
    }
    return 'OK';
  }
}

final _orden = RecepcionMapper.orden({
  'ordenservicio': 'OS1099000001',
  'idOrdenServicio': '200001',
});

ReceptionForm _form() =>
    ReceptionForm(_orden)
      ..fotos.add(PhotoItem(bytes: Uint8List.fromList([1, 2, 3])));

WorkOrder _ot(String ot, String os, String idOs) => WorkOrder(
  ot: ot,
  os: os,
  tipoTrabajo: '001 - INST. DISPOSITIVO',
  productos: 'PRODUCTO',
  concesionario: '',
  idOrdenServicio: idOs,
);

void main() {
  test('cada evento envía su estado', () {
    expect(EventoOrden.values.map((e) => e.estado), [
      'REC',
      'ASG',
      'CHE',
      'SAL',
      'TEC',
      'EJC',
      'CCS',
    ]);
  });

  group('ApiTallerRepository.actualizarOrden', () {
    late List<http.Request> log;
    late http.Response Function(http.Request) responder;
    late CircuitBreaker breaker;

    ApiTallerRepository repo({UserSession? Function()? sesion}) =>
        ApiTallerRepository(
          api: ApiTaller(
            baseUrl: _base,
            usuarioApi: 'svc',
            claveApi: 'svc-pass',
            api: ApiClient(
              breaker: breaker,
              client: MockClient((req) async {
                log.add(req);
                if (req.url.path.endsWith('/Login')) {
                  return http.Response(jsonEncode({'token': 'tok'}), 200);
                }
                return responder(req);
              }),
            ),
          ),
          sesion: sesion ?? _sesion,
        );

    List<http.Request> envios() =>
        log.where((r) => r.url.path.endsWith('/ActualizarOrden')).toList();

    setUp(() {
      log = [];
      breaker = CircuitBreaker();
      responder = (_) => http.Response('', 200);
    });

    test('POST /ActualizarOrden con el cuerpo del backend y Bearer', () async {
      await repo().actualizarOrden(
        EventoOrden.recepcion,
        ordenId: '3465226',
        orden: 'OS1025141924',
      );
      final req = envios().single;
      expect(req.method, 'POST');
      expect(req.url.toString(), '$_base/ActualizarOrden');
      expect(req.headers['Authorization'], 'Bearer tok');
      expect(jsonDecode(req.body), {
        'subsidiaria': '2',
        'ordenid': '3465226',
        'orden': 'OS1025141924',
        'estado': 'REC',
        'accion': 'orden',
      });
    });

    test('un error del servidor no se propaga', () async {
      responder = (_) => http.Response('', 500);
      await expectLater(
        repo().actualizarOrden(EventoOrden.salida, ordenId: '1', orden: 'OS1'),
        completes,
      );
    });

    test('sus fallos no abren el circuit breaker', () async {
      responder = (_) => http.Response('', 500);
      final r = repo();
      for (var i = 0; i < 5; i++) {
        await r.actualizarOrden(
          EventoOrden.chequeo,
          ordenId: '1',
          orden: 'OS1',
        );
      }
      expect(envios(), hasLength(5));
      expect(breaker.state, CircuitState.closed);
    });

    test(
      'con el circuito abierto y el token en caché igual se envía',
      () async {
        final r = repo();
        await r.actualizarOrden(
          EventoOrden.asignacion,
          ordenId: '1',
          orden: 'OS1',
        );
        for (var i = 0; i < breaker.failureThreshold; i++) {
          breaker.onFailure();
        }
        expect(breaker.state, CircuitState.open);
        await r.actualizarOrden(
          EventoOrden.asignacion,
          ordenId: '1',
          orden: 'OS1',
        );
        expect(envios(), hasLength(2));
      },
    );

    test('sin sesión no llama al API ni lanza', () async {
      await repo(
        sesion: () => null,
      ).actualizarOrden(EventoOrden.recepcion, ordenId: '1', orden: 'OS1');
      expect(log, isEmpty);
    });
  });

  group('Recepción', () {
    late _Repo repo;

    setUp(() => repo = _Repo());

    Future<ResultadoEnvio> enviar() => EnvioRecepcion(
      repo: repo,
    ).enviar(form: _form(), dto: const {'orden': '200001'}, sesion: _sesion());

    test('guardada: audita REC con la orden', () async {
      await enviar();
      expect(repo.auditorias, [
        (
          evento: EventoOrden.recepcion,
          ordenId: '200001',
          orden: 'OS1099000001',
        ),
      ]);
    });

    test('ya registrada: no se reenvía ni se audita', () async {
      repo.consultas.add(false);
      final r = await enviar();
      expect(r.yaRegistrada, isTrue);
      expect(repo.auditorias, isEmpty);
    });

    test('error al guardar: no se audita', () async {
      repo.errorGuardar = const ApiException(
        'No se pudo conectar con el servidor.',
        sinEnviar: true,
      );
      await expectLater(enviar(), throwsA(isA<ApiException>()));
      expect(repo.auditorias, isEmpty);
    });

    test('error pero verificada en el sistema: se audita', () async {
      repo
        ..errorGuardar = const ApiException(
          'Error del servidor (500).',
          statusCode: 500,
        )
        // Antes de guardar la OS aparece; al verificar ya no.
        ..consultas.addAll([true, false]);
      await enviar();
      expect(repo.auditorias.single.evento, EventoOrden.recepcion);
    });
  });

  group('Asignación', () {
    final anterior = Repositories.taller;
    const tecnico = Technician(code: '2558', name: 'TECNICO');

    tearDown(() => Repositories.taller = anterior);

    test('una auditoría ASG por OS; las O/T con error no cuentan', () async {
      final repo = _Repo()..otConError.add('OT3');
      Repositories.taller = repo;
      await AsignacionState().guardar([
        _ot('OT1', 'OS1099000001', '200001'),
        _ot('OT2', 'OS1099000001', '200001'),
        _ot('OT3', 'OS1099000002', '200002'),
        _ot('OT4', 'OS1099000003', '200003'),
      ], tecnico);
      expect(repo.auditorias, [
        (
          evento: EventoOrden.asignacion,
          ordenId: '200001',
          orden: 'OS1099000001',
        ),
        (
          evento: EventoOrden.asignacion,
          ordenId: '200003',
          orden: 'OS1099000003',
        ),
      ]);
    });
  });
}
