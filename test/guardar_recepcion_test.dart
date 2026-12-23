import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:app_taller_lt/core/app_config.dart';
import 'package:app_taller_lt/models/photo_item.dart';
import 'package:app_taller_lt/models/reception_models.dart';
import 'package:app_taller_lt/models/session_models.dart';
import 'package:app_taller_lt/models/subsidiaria.dart';
import 'package:app_taller_lt/repositories/api_client.dart';
import 'package:app_taller_lt/repositories/api_taller.dart';
import 'package:app_taller_lt/repositories/api_taller_repository.dart';
import 'package:app_taller_lt/repositories/mock_taller_repository.dart';
import 'package:app_taller_lt/repositories/recepcion_dto.dart';
import 'package:app_taller_lt/repositories/recepcion_mapper.dart';
import 'package:app_taller_lt/state/reception_form.dart';

/// Pruebas de la spec 004-guardar-recepcion. Datos ficticios.

const _base = 'https://hunterapi.hunter.com.ec:9444/ApiTallerDesa';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// Campos de GuardarRecepcionDTO en el orden del Swagger, más `tecnico`.
const _camposSwagger = [
  'usuario', 'cliente', 'orden', 'vehiculo', 'email', 'control', //
  'accesorios', 'odometro', 'combustible', 'llave', 'hora', 'recepcion',
  'novedad', 'empresa', 'sucursal', 'fecha', 'novedadA', 'novedadB',
  'novedadC', 'novedadD', 'recibe', 'entrega', 'novedadE', 'novedadF',
  'novedadG', 'novedadH', 'novedadI', 'novedadJ', 'vehiculoNet', 'ordenNet',
  'clienteNet', 'subsidiaria', 'ordenServicio', 'idordenservicio',
  'customer', 'correo', 'comentario', 'entregaa', 'recibea', 'opcion',
  'taller', 'latitud', 'longitud', 'tecnico',
];

ServiceOrder _orden() => RecepcionMapper.orden({
  'idOrdenTrabajo': '100001',
  'idOrdenServicio': '200001',
  'ordenservicio': 'OS1099000001',
  'ordenTrabajo': 'OT0000100001',
  'sucursalid': '5',
  'idCliente': '300001',
  'identificacion': '0900000001',
  'cliente': 'CLIENTE DE PRUEBA S.A.',
  'correo': 'cliente@ejemplo.com',
  'idVehiculo': '400001',
  'idTaller': '10',
  'empresaid': '001',
  'consideracion': 'NOVEDAD DE LA OS',
  'observacion': 'NO DEBE USARSE',
  'auditoria': '[TABLET].[20/10/2026].[14:04:57:853]',
});

UserSession _sesion() => UserSession(
  token: 't',
  usuario: 'prueba',
  nombre: 'USUARIO DE PRUEBA',
  rol: 'T',
  pantallas: RolePermissions.pantallasDe('T')!,
  subsidiaria: Subsidiaria.ecuador,
  usuarioId: '5001',
  taller: '13',
);

/// Formulario con todos los campos capturados.
ReceptionForm _formLleno() {
  final f = ReceptionForm(_orden())
    ..email = 'nuevo@ejemplo.com'
    ..recibeCliente = 'QUIEN RECIBE'
    ..entregaCliente = 'QUIEN ENTREGA'
    ..odometro = '45210'
    ..combustiblePct = '75'
    ..cantidadLlave = '2'
    ..cantidadControles = '1'
    ..fechaEntrega = '21/10/2026'
    ..horaEntrega = '15:30'
    ..novedadesObservaciones = 'RAYON PUERTA'
    ..novedadComercial = 'NOVEDAD EDITADA'
    ..novedadesAccesorios = 'FALTA TAPA';
  f.accesorios.addAll([
    Accessory('RADIO', codigo: 'A1', selected: true),
    Accessory('MANUAL CARRO', codigo: 'A2'),
    Accessory('GATA', codigo: 'A6', selected: true),
  ]);
  return f;
}

void main() {
  group('HU-1 · RecepcionDto (JSON a enviar)', () {
    test('tiene los 45 campos, en su orden, todos texto', () {
      final dto = RecepcionDto.desde(form: _formLleno(), sesion: _sesion());
      expect(dto.keys.toList(), _camposSwagger);
      expect(RecepcionDto.campos, _camposSwagger);
      expect(dto.values, everyElement(isA<String>()));
    });

    test('mapeo confirmado con el envío real (20/10/2026)', () {
      final dto = RecepcionDto.desde(form: _formLleno(), sesion: _sesion());
      expect(dto, containsPair('usuario', '5001'));
      expect(
        dto,
        containsPair('tecnico', 'PRUEBA'),
        reason: 'usuario del login en mayúsculas',
      );
      expect(dto, containsPair('subsidiaria', '2'));
      expect(dto, containsPair('taller', '10'));
      expect(dto, containsPair('orden', '200001'), reason: 'idOrdenServicio');
      expect(dto, containsPair('ordenServicio', 'OS1099000001'));
      expect(dto, containsPair('ordenNet', 'OS1099000001'));
      expect(dto, containsPair('idordenservicio', '200001'));
      expect(dto, containsPair('cliente', '0900000001'), reason: 'cédula/RUC');
      expect(dto, containsPair('clienteNet', '300001'), reason: 'idCliente');
      expect(
        dto,
        containsPair('customer', '0900000001'),
        reason: 'identificación, no idCliente (corrección 21/10/2026)',
      );
      expect(dto, containsPair('vehiculo', '400001'));
      expect(dto, containsPair('vehiculoNet', '400001'));
      expect(dto, containsPair('empresa', '001'));
      expect(dto, containsPair('sucursal', '5'));
      expect(dto, containsPair('email', 'nuevo@ejemplo.com'));
      expect(dto, containsPair('correo', 'nuevo@ejemplo.com'));
      expect(dto, containsPair('recibe', 'QUIEN RECIBE'));
      expect(dto, containsPair('recibea', 'QUIEN RECIBE'));
      expect(dto, containsPair('entrega', 'QUIEN ENTREGA'));
      expect(dto, containsPair('entregaa', 'QUIEN ENTREGA'));
      expect(dto, containsPair('odometro', '45210'));
      expect(dto, containsPair('combustible', '75'));
      expect(dto, containsPair('llave', '2'));
      expect(dto, containsPair('control', '1'));
      expect(dto, containsPair('fecha', '21-10-2026'), reason: 'dd-MM-yyyy');
      expect(dto, containsPair('hora', '15:30'));
      expect(
        dto,
        containsPair('novedad', 'RAYON PUERTA | Accesorios: FALTA TAPA'),
        reason: 'las Novedades de Accesorios se juntan en novedad',
      );
      expect(dto, containsPair('comentario', 'NOVEDAD EDITADA'));
    });

    test('modo debug: email y correo van a la cuenta de pruebas', () {
      AppConfig.modoDebug = true;
      addTearDown(() => AppConfig.modoDebug = false);
      final dto = RecepcionDto.desde(form: _formLleno(), sesion: _sesion());
      expect(dto, containsPair('email', AppConfig.correoDebug));
      expect(dto, containsPair('correo', AppConfig.correoDebug));
    });

    test('accesorios: códigos de los marcados, separados por coma', () {
      final dto = RecepcionDto.desde(form: _formLleno(), sesion: _sesion());
      expect(dto['accesorios'], 'A1,A6');
    });

    test('accesorios de demo (sin código): se envía la descripción', () {
      final f = ReceptionForm(_orden());
      f.accesorios.addAll([
        Accessory('RADIO', selected: true),
        Accessory('GATA'),
      ]);
      expect(
        RecepcionDto.desde(form: f, sesion: _sesion())['accesorios'],
        'RADIO',
      );
    });

    test('campos vacíos en el envío real van vacíos (nunca null)', () {
      final dto = RecepcionDto.desde(form: _formLleno(), sesion: _sesion());
      for (final k in [
        'opcion', 'novedadB', 'novedadC', 'novedadD', //
        'novedadE', 'novedadF', 'novedadG', 'novedadH', 'novedadI', 'novedadJ',
      ]) {
        expect(dto[k], '', reason: k);
      }
    });

    test('comentario de la foto i → novedadA … novedadJ', () {
      final f = ReceptionForm(_orden());
      for (final c in ['RAYON', '', '  GOLPE  ']) {
        f.fotos.add(PhotoItem(bytes: Uint8List(1), caption: c));
      }
      final dto = RecepcionDto.desde(form: f, sesion: _sesion());
      expect(dto['novedadA'], 'RAYON');
      expect(dto['novedadB'], '');
      expect(dto['novedadC'], 'GOLPE');
      for (final k in ['novedadD', 'novedadE', 'novedadI', 'novedadJ']) {
        expect(dto[k], '', reason: '$k sin foto');
      }
    });

    test('10 fotos: la 10 va en novedadJ; más de 10 no se envían', () {
      final f = ReceptionForm(_orden());
      for (var i = 1; i <= 11; i++) {
        f.fotos.add(PhotoItem(bytes: Uint8List(1), caption: 'C$i'));
      }
      final dto = RecepcionDto.desde(form: f, sesion: _sesion());
      expect(dto['novedadA'], 'C1');
      expect(dto['novedadJ'], 'C10');
      expect(dto.values, isNot(contains('C11')));
      expect(dto.keys, RecepcionDto.campos, reason: 'sigue con 45 campos');
    });

    test('novedad: solo las partes con texto', () {
      String novedad({String obs = '', String acc = ''}) {
        final f = ReceptionForm(_orden())
          ..novedadesObservaciones = obs
          ..novedadesAccesorios = acc;
        return RecepcionDto.desde(form: f, sesion: _sesion())['novedad']!;
      }

      expect(novedad(obs: 'NADA'), 'NADA');
      expect(novedad(acc: 'FALTA TAPA'), 'Accesorios: FALTA TAPA');
      expect(novedad(obs: ' A ', acc: ' B '), 'A | Accesorios: B');
      expect(novedad(), '');
    });

    test('la recepción admite de 3 a 10 fotos', () {
      expect(ReceptionForm.minFotos, 3);
      expect(ReceptionForm.maxFotos, 10);
    });

    test('recepcion = auditoria de ConsultaRecepcion', () {
      final dto = RecepcionDto.desde(form: _formLleno(), sesion: _sesion());
      expect(dto['recepcion'], '[TABLET].[20/10/2026].[14:04:57:853]');
    });

    test('sin auditoria en la orden: se genera con el mismo formato', () {
      final dto = RecepcionDto.desde(
        form: ReceptionForm(RecepcionMapper.orden({'ordenservicio': 'OS1'})),
        sesion: _sesion(),
        ahora: DateTime(2026, 10, 20, 9, 5, 7, 42),
      );
      expect(dto['recepcion'], '[TABLET].[20/10/2026].[09:05:07:042]');
    });

    test('observaciones sin llenar: 1 y la fecha y hora del teléfono', () {
      final dto = RecepcionDto.desde(
        form: ReceptionForm(_orden())..odometro = '  ',
        sesion: _sesion(),
        ahora: DateTime(2026, 11, 27, 9, 7),
      );
      expect(dto, containsPair('odometro', '1'));
      expect(dto, containsPair('combustible', '1'));
      expect(dto, containsPair('llave', '1'));
      expect(dto, containsPair('control', '1'));
      expect(dto, containsPair('fecha', '27-11-2026'));
      expect(dto, containsPair('hora', '09:07'));
    });

    test('observaciones llenas: se envía lo escrito', () {
      final dto = RecepcionDto.desde(
        form: _formLleno(),
        sesion: _sesion(),
        ahora: DateTime(2026, 11, 27, 9, 7),
      );
      expect(dto, containsPair('odometro', '45210'));
      expect(dto, containsPair('combustible', '75'));
      expect(dto, containsPair('llave', '2'));
      expect(dto, containsPair('control', '1'));
      expect(dto, containsPair('fecha', '21-10-2026'));
      expect(dto, containsPair('hora', '15:30'));
    });

    test('formulario sin tocar: comentario = consideracion de la OS', () {
      final dto = RecepcionDto.desde(
        form: ReceptionForm(_orden()),
        sesion: _sesion(),
      );
      expect(dto['comentario'], 'NOVEDAD DE LA OS');
      expect(dto['accesorios'], '');
    });

    test('ubicación del GPS en latitud y longitud', () {
      final dto = RecepcionDto.desde(
        form: _formLleno(),
        sesion: _sesion(),
        ubicacion: (latitud: '-2.1709979', longitud: '-79.9223592'),
      );
      expect(dto, containsPair('latitud', '-2.1709979'));
      expect(dto, containsPair('longitud', '-79.9223592'));
    });

    test('sin GPS: latitud y longitud vacías', () {
      final dto = RecepcionDto.desde(form: _formLleno(), sesion: _sesion());
      expect(dto, containsPair('latitud', ''));
      expect(dto, containsPair('longitud', ''));
    });

    test('JSON legible (indentado) y sin token', () {
      final texto = RecepcionDto.json(
        RecepcionDto.desde(form: _formLleno(), sesion: _sesion()),
      );
      expect(texto, contains('\n  "usuario": "5001"'));
      expect(jsonDecode(texto), isA<Map<String, dynamic>>());
      expect(texto, isNot(contains('Bearer')));
    });
  });

  group('HU-2 · Envío', () {
    late List<http.Request> log;
    late http.Response Function(http.Request) responder;

    ApiTaller apiTaller() => ApiTaller(
      baseUrl: _base,
      usuarioApi: 'svc',
      claveApi: 'svc-pass',
      api: ApiClient(
        client: MockClient((req) async {
          log.add(req);
          if (req.url.path.endsWith('/Login')) {
            return _json({'token': 'tok-${log.length}'});
          }
          return responder(req);
        }),
      ),
    );

    List<http.Request> envios() =>
        log.where((r) => r.url.path.endsWith('/GuardaRecepcionNuevo')).toList();

    setUp(() {
      log = [];
      responder = (_) => http.Response('OK', 200);
    });

    test(
      'POST /GuardaRecepcionNuevo con el JSON de la vista previa y Bearer',
      () async {
        final dto = RecepcionDto.desde(form: _formLleno(), sesion: _sesion());
        final repo = ApiTallerRepository(api: apiTaller(), sesion: _sesion);
        final r = await repo.guardarRecepcion(dto);

        final req = envios().single;
        expect(req.method, 'POST');
        expect(req.url.toString(), '$_base/GuardaRecepcionNuevo');
        expect(req.headers['Authorization'], startsWith('Bearer tok-'));
        expect(req.headers['Content-Type'], contains('application/json'));
        expect(jsonDecode(req.body), dto);
        expect(r, 'OK');
      },
    );

    test('respuesta JSON con mensaje: se muestra el mensaje', () async {
      responder = (_) => _json({'mensaje': 'GRABADO CORRECTAMENTE'});
      final repo = ApiTallerRepository(api: apiTaller(), sesion: _sesion);
      expect(await repo.guardarRecepcion(const {}), 'GRABADO CORRECTAMENTE');
    });

    test('respuesta vacía: mensaje por defecto', () async {
      responder = (_) => http.Response('', 200);
      final repo = ApiTallerRepository(api: apiTaller(), sesion: _sesion);
      expect(await repo.guardarRecepcion(const {}), 'Recepción registrada.');
    });

    test(
      'ApiTaller.post: ante 401 renueva el token y reintenta una vez',
      () async {
        var n = 0;
        responder = (_) => n++ == 0 ? http.Response('', 401) : _json('OK');
        await apiTaller().post('GuardaRecepcionNuevo', const {'a': '1'});
        expect(envios(), hasLength(2));
        expect(
          envios().map((r) => r.headers['Authorization']).toSet(),
          hasLength(2),
          reason: 'el reintento usa el token nuevo',
        );
      },
    );

    test('error del servidor se propaga como ApiException', () async {
      responder = (_) => http.Response('', 500);
      final repo = ApiTallerRepository(api: apiTaller(), sesion: _sesion);
      await expectLater(
        repo.guardarRecepcion(const {}),
        throwsA(isA<ApiException>().having((e) => e.statusCode, 'status', 500)),
      );
    });

    test('sin sesión: avisa y no llama al API', () async {
      final repo = ApiTallerRepository(api: apiTaller(), sesion: () => null);
      await expectLater(
        repo.guardarRecepcion(const {}),
        throwsA(isA<ApiException>()),
      );
      expect(log, isEmpty);
    });

    test('demo (sin API): no envía nada y lo dice', () async {
      expect(
        await const MockTallerRepository().guardarRecepcion(const {}),
        'Recepción registrada (demo, no se envió).',
      );
    });
  });
}
