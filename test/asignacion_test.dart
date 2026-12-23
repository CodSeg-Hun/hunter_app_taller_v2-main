import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:app_taller_lt/models/session_models.dart';
import 'package:app_taller_lt/models/subsidiaria.dart';
import 'package:app_taller_lt/models/workshop_models.dart';
import 'package:app_taller_lt/repositories/api_client.dart';
import 'package:app_taller_lt/repositories/api_taller.dart';
import 'package:app_taller_lt/repositories/api_taller_repository.dart';
import 'package:app_taller_lt/repositories/app_repositories.dart';
import 'package:app_taller_lt/repositories/asignacion_mapper.dart';
import 'package:app_taller_lt/repositories/mock_taller_repository.dart';
import 'package:app_taller_lt/state/asignacion_state.dart';

/// Pruebas de la spec 006-asignacion-tecnico (consulta y guardado). Datos ficticios
/// con la forma real de Desa (27/10/2026).

const _base = 'https://hunterapi.hunter.com.ec:9444/ApiTallerDesa';

/// Asignación que falla con [errores] (en orden) y luego guarda.
class _RepoCortes extends MockTallerRepository {
  _RepoCortes(this.errores);

  final List<ApiException> errores;
  int intentos = 0;

  @override
  Future<String> guardarAsignacion(
    WorkOrder w, {
    required Technician tecnico,
    required bool fueraTaller,
    required bool fueraCiudad,
  }) async {
    intentos++;
    if (errores.isNotEmpty) throw errores.removeAt(0);
    return 'OK';
  }
}

const _corte = ApiException('Sin conexión.', sinEnviar: true);

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Una fila de ConsultaSupervisor con la forma real y datos ficticios.
Map<String, Object> _fila({
  String os = 'OS1099000001',
  String ot = 'OT0000100001',
  String idtecnico = '0',
  String tecnico = 'SIN ASIGNAR',
  String fueraTaller = 'N',
  String fueraCiudad = 'N',
}) => {
  'idVehiculo': '400001',
  'idOrdenServicio': '200001',
  'estadoOT': 'V - VENTAS',
  'ordenservicio': os,
  'idCliente': '300001',
  'identificacion': '0900000001',
  'cliente': 'CLIENTE DE PRUEBA S.A.',
  'idOrdenTrabajo': '100001',
  'ordenTrabajo': ot,
  'tipoTrabajo': '001 - INST. DISPOSITIVO',
  'codigoVehiculo': '400001',
  'vehiculo': 'PLC.:ABC-1234 MOT.:MOT123 CHA.:CHA123 MAR.:KIA TIP.:SEDAN COL.',
  'idTurno': '500001',
  'turno': 'MAM',
  'horaTurno': '16:30',
  'fecha': '19 OCTUBRE 2026',
  'idTaller': '10',
  'Taller': 'GUAYAQUIL VERNAZA',
  'ciudad': 'Guayaquil',
  'producto': 'IHL - VENT HUNTER RASTREO DISPOSITIVO',
  'idtecnico': idtecnico,
  'tecnico': tecnico,
  'grupo': 'G1',
  'fueraCiudad': fueraCiudad,
  'fueraTaller': fueraTaller,
  'consideracion': '',
  'comentario': 'FLOTA 04',
  'motivo': '',
  'concesionario': '9980000000006 SIN CONCESIONARIOS',
  'familia': 'HU',
};

Map<String, Object> _combo(List<(String, String)> items) => {
  'respuesta': [
    for (final (c, d) in items) {'codigo': c, 'descripcion': d},
  ],
};

UserSession _sesion() => UserSession(
  token: 't',
  usuario: 'supervisor',
  nombre: 'SUPERVISOR DE PRUEBA',
  rol: 'S',
  pantallas: RolePermissions.pantallasDe('S')!,
  subsidiaria: Subsidiaria.ecuador,
  usuarioId: '5001',
  usuarioNet: '2650',
  taller: '13',
);

void main() {
  group('HU-2 · Parámetros de ConsultaSupervisor', () {
    Map<String, String> p({
      String os = '',
      String taller = '10',
      bool soloRecepcionada = false,
      DateTime? desde,
      DateTime? hasta,
    }) => AsignacionMapper.parametros(
      usuario: '5001',
      subsidiaria: '2',
      os: os,
      taller: taller,
      soloRecepcionada: soloRecepcionada,
      desde: desde ?? DateTime(2026, 10, 1),
      hasta: hasta ?? DateTime(2026, 10, 27),
    );

    test('todos los filtros, fechas dd/MM/yyyy y opción normal', () {
      expect(p(os: '1099000001'), {
        'fechaini': '01/10/2026',
        'fechafin': '27/10/2026',
        'ordenServicio': 'OS1099000001',
        'opcion': '7',
        'taller': '10',
        'usuario': '5001',
        'subsidiaria': '2',
      });
    });

    test('OS: con o sin prefijo se envía OS + número', () {
      expect(p(os: ' os1099000001 ')['ordenServicio'], 'OS1099000001');
      expect(p(os: 'OS1099000001')['ordenServicio'], 'OS1099000001');
    });

    test('sin número de OS se envía "0", nunca "OS" solo (FR-003)', () {
      expect(p()['ordenServicio'], '0');
      expect(p(os: 'OS')['ordenServicio'], '0');
      expect(p(os: '  ')['ordenServicio'], '0');
    });

    test('O/S Recepcionada → opción 23', () {
      expect(p(soloRecepcionada: true)['opcion'], '23');
    });

    test('taller vacío = "0" (todos)', () {
      expect(p(taller: '')['taller'], '0');
    });

    test('sin fecha final se usa la inicial', () {
      final q = AsignacionMapper.parametros(
        usuario: '5001',
        subsidiaria: '2',
        desde: DateTime(2026, 10, 19),
      );
      expect(q['fechaini'], '19/10/2026');
      expect(q['fechafin'], '19/10/2026');
    });
  });

  group('HU-2 · Mapeo de ConsultaSupervisor → WorkOrder', () {
    test('mapea los campos de la tarjeta', () {
      final w = AsignacionMapper.lista({
        'results': [_fila()],
      }).single;
      expect(w.os, 'OS1099000001');
      expect(w.ot, 'OT0000100001');
      expect(w.cliente, 'CLIENTE DE PRUEBA S.A.');
      expect(w.identificacion, '0900000001');
      expect(w.vehiculo, startsWith('PLC.:ABC-1234'));
      expect(w.productos, 'IHL - VENT HUNTER RASTREO DISPOSITIVO');
      expect(w.tipoTrabajo, '001 - INST. DISPOSITIVO');
      expect(w.concesionario, '9980000000006 SIN CONCESIONARIOS');
      expect(w.comentario, 'FLOTA 04');
    });

    test('guarda los ids para el guardado (FR-004)', () {
      final w = AsignacionMapper.ordenTrabajo(_fila());
      expect(w.idOrdenServicio, '200001');
      expect(w.idOrdenTrabajo, '100001');
      expect(w.idVehiculo, '400001');
      expect(w.idCliente, '300001');
      expect(w.grupo, 'G1');
      expect(w.familia, 'HU');
      expect(w.idTaller, '10');
      expect(w.idTurno, '500001');
    });

    test('idtecnico "0" o vacío = SIN ASIGNAR', () {
      expect(
        AsignacionMapper.ordenTrabajo(_fila()).tecnico,
        same(Technician.sinAsignar),
      );
      expect(
        AsignacionMapper.ordenTrabajo(_fila(idtecnico: '')).asignado,
        isFalse,
      );
    });

    test('técnico asignado', () {
      final w = AsignacionMapper.ordenTrabajo(
        _fila(idtecnico: '2558', tecnico: 'TECNICO UNO'),
      );
      expect(w.asignado, isTrue);
      expect(w.tecnico.code, '2558');
      expect(w.tecnico.name, 'TECNICO UNO');
    });

    test('Fuera Taller / Fuera Ciudad: S/N → check (FR-005)', () {
      final w = AsignacionMapper.ordenTrabajo(
        _fila(fueraTaller: 'S', fueraCiudad: 'n'),
      );
      expect(w.fueraTaller, isTrue);
      expect(w.fueraCiudad, isFalse);
    });

    test('lista: JSON como string, vacío y formatos inesperados', () {
      expect(
        AsignacionMapper.lista(
          jsonEncode({
            'results': [_fila(), _fila(ot: 'OT0000100002')],
          }),
        ),
        hasLength(2),
      );
      expect(AsignacionMapper.lista({'results': []}), isEmpty);
      expect(AsignacionMapper.lista('texto'), isEmpty);
      expect(AsignacionMapper.lista(null), isEmpty);
    });
  });

  group('HU-1 · Combos de ConsultatecnicoAsignar', () {
    test('talleres: "TODOS LOS TALLERES" primero', () {
      final t = AsignacionMapper.talleres(
        _combo([
          ('1', 'GUAYAQUIL EXPRESS'),
          ('10', 'GUAYAQUIL VERNAZA'),
          ('0', 'TODOS LOS TALLERES'),
        ]),
      );
      expect(t.map((t) => t.codigo), ['0', '1', '10']);
      expect(t.first.todos, isTrue);
    });

    test('técnicos: sin "SIN ASIGNAR" y con nombres recortados', () {
      final t = AsignacionMapper.tecnicos(
        _combo([
          ('2558', 'TECNICO UNO '),
          ('2438', 'TECNICO DOS'),
          ('0', 'SIN ASIGNAR'),
        ]),
      );
      expect(t.map((t) => t.code), ['2558', '2438']);
      expect(t.first.name, 'TECNICO UNO');
    });

    test('formato inesperado = lista vacía', () {
      expect(AsignacionMapper.combo({'results': []}), isEmpty);
      expect(AsignacionMapper.combo(null), isEmpty);
    });
  });

  group('ApiTallerRepository · Asignación', () {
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
        'ConsultaSupervisor': () => _json({
          'results': [_fila()],
        }),
        'ConsultatecnicoAsignar': () =>
            _json(_combo([('2558', 'TECNICO UNO'), ('0', 'SIN ASIGNAR')])),
      };
    });

    test('lista: usuario y subsidiaria salen de la sesión (FR-006)', () async {
      final r = await repo().fetchAsignacion(
        os: '1099000001',
        taller: '10',
        desde: DateTime(2026, 10, 19),
        hasta: DateTime(2026, 10, 19),
      );
      expect(r.single.ot, 'OT0000100001');
      final req = llamadasA('ConsultaSupervisor').single;
      expect(req.method, 'GET');
      expect(req.url.queryParameters, {
        'fechaini': '19/10/2026',
        'fechafin': '19/10/2026',
        'ordenServicio': 'OS1099000001',
        'opcion': '7',
        'taller': '10',
        'usuario': '5001',
        'subsidiaria': '2',
      });
      expect(req.headers['Authorization'], 'Bearer tok');
    });

    test(
      'combo de técnicos: opción 4 con el supervisor de la sesión',
      () async {
        final t = await repo().fetchTecnicosAsignar();
        expect(t.single.code, '2558');
        expect(llamadasA('ConsultatecnicoAsignar').single.url.queryParameters, {
          'opcion': '4',
          'usuario': '5001',
          'subsidiaria': '2',
        });
      },
    );

    test('combo de talleres: opción 6', () async {
      await repo().fetchTalleresAsignacion();
      expect(
        llamadasA(
          'ConsultatecnicoAsignar',
        ).single.url.queryParameters['opcion'],
        '6',
      );
    });

    test('sin sesión: avisa y no llama al API', () async {
      sesion = null;
      await expectLater(repo().fetchAsignacion(), throwsA(isA<ApiException>()));
      await expectLater(
        repo().fetchTecnicosAsignar(),
        throwsA(isA<ApiException>()),
      );
      expect(log, isEmpty);
    });

    test('error del servidor se propaga como ApiException', () async {
      rutas['ConsultaSupervisor'] = () => http.Response('', 500);
      await expectLater(
        repo().fetchAsignacion(),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 500)),
      );
    });

    group('guardar (spec 006 v2)', () {
      final w = AsignacionMapper.ordenTrabajo(_fila());
      const tec = Technician(code: '2558', name: 'TECNICO UNO');

      Map<String, dynamic> cuerpo() =>
          jsonDecode(llamadasA('GuardartecnicoAsignadoSysHunter').single.body)
              as Map<String, dynamic>;

      test('POST con el GuardarTecnicoDTO completo y opcion 8', () async {
        rutas['GuardartecnicoAsignadoSysHunter'] = () => _json('OK');
        final m = await repo().guardarAsignacion(
          w,
          tecnico: tec,
          fueraTaller: true,
          fueraCiudad: false,
        );
        expect(m, 'OK');
        final req = llamadasA('GuardartecnicoAsignadoSysHunter').single;
        expect(req.method, 'POST');
        expect(req.headers['Authorization'], 'Bearer tok');
        expect(cuerpo(), {
          'opcion': '8',
          'usuario': '2650', // UsuarioNet, no usuarioId
          'orderServicio': '200001',
          'orderTrabajo': '100001',
          'vehiculo': '400001',
          'cliente': '300001',
          'grupo': 'HU',
          'taller': '10',
          'atencionturno': '500001',
          'tecnico': '2558',
          'tallerFuera': 'S',
          'tallerCiudad': 'N',
          'ordenServicioNetsuite': 'OS1099000001',
          'ordenTrabajoNetsuite': 'OT0000100001',
          'VehiculoNetsuite': '400001',
          'clienteNetsuite': '300001',
          'subsidiaria': '2',
        });
      });

      test('SIN ASIGNAR: técnico "0" y Fuera Taller/Ciudad en "N"', () async {
        rutas['GuardartecnicoAsignadoSysHunter'] = () => _json('');
        final m = await repo().guardarAsignacion(
          w,
          tecnico: Technician.sinAsignar,
          fueraTaller: true,
          fueraCiudad: true,
        );
        expect(m, 'Asignación guardada.');
        expect(cuerpo()['tecnico'], '0');
        expect(cuerpo()['tallerFuera'], 'N');
        expect(cuerpo()['tallerCiudad'], 'N');
      });

      test(
        'HTTP 200 con CODIGO 3 (respuesta real de Desa) no es error',
        () async {
          rutas['GuardartecnicoAsignadoSysHunter'] = () => _json(
            jsonEncode([
              {
                'CODIGO': '3',
                'MENSAJE': 'TURNO YA FUE ASIGNADO AL TECNICO',
                'HORA': '08:00',
                'TURNO': '1303926',
              },
            ]),
          );
          final m = await repo().guardarAsignacion(
            w,
            tecnico: tec,
            fueraTaller: false,
            fueraCiudad: false,
          );
          expect(m, 'CODIGO 3: TURNO YA FUE ASIGNADO AL TECNICO');
        },
      );

      test('estado: solo aplica el técnico a las O/T que se guardaron', () async {
        final ok = AsignacionMapper.ordenTrabajo(_fila(ot: 'OT0000100001'));
        final mal = AsignacionMapper.ordenTrabajo(_fila(ot: 'OT0000100002'));
        final r0 = repo();
        // La segunda llamada falla (500): la primera O/T se guarda, la otra no.
        var n = 0;
        rutas['GuardartecnicoAsignadoSysHunter'] = () =>
            ++n == 1 ? _json('OK') : http.Response('', 500);
        final anterior = Repositories.taller;
        Repositories.taller = r0;
        addTearDown(() => Repositories.taller = anterior);

        final r = await AsignacionState().guardar([ok, mal], tec);
        expect(r.guardadas, 1);
        expect(r.errores.single, startsWith('OT0000100002'));
        expect(ok.tecnico.code, '2558');
        expect(mal.tecnico, Technician.sinAsignar);
      });

      test('estado: avance por O/Trabajo para el aviso "Grabando"', () async {
        final a = AsignacionMapper.ordenTrabajo(_fila(ot: 'OT0000100001'));
        final b = AsignacionMapper.ordenTrabajo(_fila(ot: 'OT0000100002'));
        final r0 = repo();
        rutas['GuardartecnicoAsignadoSysHunter'] = () => _json('OK');
        final anterior = Repositories.taller;
        Repositories.taller = r0;
        addTearDown(() => Repositories.taller = anterior);

        final st = AsignacionState();
        final avance = <String>[];
        st.addListener(() => avance.add(
            '${st.guardando ? 'G' : '-'} ${st.procesadas}/${st.totalGuardar}'));
        await st.guardar([a, b], tec);
        expect(avance, ['G 0/2', 'G 1/2', 'G 2/2', '- 2/2']);
        expect(st.guardando, isFalse);
      });

      test('sin sesión: no envía nada', () async {
        sesion = null;
        await expectLater(
          repo().guardarAsignacion(
            w,
            tecnico: tec,
            fueraTaller: false,
            fueraCiudad: false,
          ),
          throwsA(isA<ApiException>()),
        );
        expect(log, isEmpty);
      });
    });
  });

  group('Modo demo (FR-007)', () {
    test('O/Trabajo de ejemplo traen cliente y vehículo de su OS', () async {
      final r = await const MockTallerRepository().fetchAsignacion();
      expect(r, isNotEmpty);
      expect(r.first.cliente, isNotEmpty);
      expect(r.first.vehiculo, startsWith('PLC.:'));
    });

    test('combos de ejemplo: "TODOS" primero con código 0', () async {
      final t = await const MockTallerRepository().fetchTalleresAsignacion();
      expect(t.first.todos, isTrue);
      expect(
        await const MockTallerRepository().fetchTecnicosAsignar(),
        isNotEmpty,
      );
    });
  });

  group('Asignación: reintento por corte de conexión', () {
    late WorkOrder w;
    final anterior = Repositories.taller;
    const tecnico = Technician(code: '2558', name: 'TECNICO');

    setUp(() {
      w = AsignacionMapper.ordenTrabajo(_fila());
      AsignacionState.pausaReintento = Duration.zero;
      AsignacionState.esperaMaxima = const Duration(seconds: 5);
    });

    tearDown(() {
      Repositories.taller = anterior;
      AsignacionState.pausaReintento = const Duration(seconds: 3);
      AsignacionState.esperaMaxima = const Duration(minutes: 3);
    });

    test('se corta 2 veces y al tercer intento guarda', () async {
      final repo = _RepoCortes([_corte, _corte]);
      Repositories.taller = repo;
      final st = AsignacionState();
      final vistos = <int>[];
      st.addListener(() => vistos.add(st.reintentos));
      final r = await st.guardar([w], tecnico);
      expect(r.guardadas, 1);
      expect(r.errores, isEmpty);
      expect(repo.intentos, 3);
      expect(vistos, containsAllInOrder([1, 2]),
          reason: 'el aviso muestra "reintentando (n)"');
    });

    test('error del servidor (500): no reintenta', () async {
      final repo = _RepoCortes([
        const ApiException('Error del servidor (500).', statusCode: 500),
      ]);
      Repositories.taller = repo;
      final r = await AsignacionState().guardar([w], tecnico);
      expect(r.guardadas, 0);
      expect(repo.intentos, 1);
    });

    test('pasado el tiempo máximo deja de reintentar', () async {
      AsignacionState.esperaMaxima = Duration.zero;
      final repo = _RepoCortes([_corte, _corte, _corte]);
      Repositories.taller = repo;
      final r = await AsignacionState().guardar([w], tecnico);
      expect(r.guardadas, 0);
      expect(repo.intentos, 1);
    });
  });
}
