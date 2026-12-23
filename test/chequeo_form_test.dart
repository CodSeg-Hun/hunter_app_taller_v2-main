import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:app_taller_lt/core/ubicacion.dart';
import 'package:app_taller_lt/models/chequeo_detalle.dart';
import 'package:app_taller_lt/models/photo_item.dart';
import 'package:app_taller_lt/models/session_models.dart';
import 'package:app_taller_lt/models/subsidiaria.dart';
import 'package:app_taller_lt/models/workshop_models.dart';
import 'package:app_taller_lt/repositories/api_client.dart';
import 'package:app_taller_lt/repositories/api_taller.dart';
import 'package:app_taller_lt/repositories/api_taller_repository.dart';
import 'package:app_taller_lt/repositories/app_repositories.dart';
import 'package:app_taller_lt/repositories/asignacion_mapper.dart';
import 'package:app_taller_lt/repositories/chequeo_form_mapper.dart';
import 'package:app_taller_lt/repositories/chequeo_mapper.dart';
import 'package:app_taller_lt/repositories/mock_taller_repository.dart';
import 'package:app_taller_lt/repositories/recepcion_mapper.dart';
import 'package:app_taller_lt/repositories/taller_repository.dart';
import 'package:app_taller_lt/screens/chequeo/chequeo_form_screen.dart';
import 'package:app_taller_lt/state/chequeo_form_state.dart';

/// Pruebas de la spec 008 (formulario de Chequeo contra ApiTaller). Datos
/// ficticios con la forma real de Desa (OS1025141883, 29/10/2026).

const _base = 'https://hunterapi.hunter.com.ec:9444/ApiTallerDesa';

http.Response _json(Object body, [int status = 200]) => http.Response.bytes(
  utf8.encode(jsonEncode(body)),
  status,
  headers: {'content-type': 'application/json; charset=utf-8'},
);

/// El API envía estas listas como JSON serializado dentro de un string.
http.Response _texto(Object body) => _json(jsonEncode(body));

final _op1 = {
  'results': [
    {
      'idordenservicio': '200001',
      'ordenservicio': 'OS1099000001',
      'ubicacion': 'Guayaquil',
      'vehiculo': 'PLC.:ABC-1234 MOT.:M1 CHA.:C1 MAR.:KIA TIP.:SEDAN MOD.:RIO',
      'motor': 'M1',
      'placa': 'ABC-1234',
      'chasis': 'C1',
      'marca': 'KIA',
      'modelo': 'RIO LX',
      'color': 'AZUL',
      'anio': '2015',
      'idcliente': '300001',
      'cliente': 'CLIENTE DE PRUEBA S.A.',
      'identificacion': '0900000001',
      'direccion': 'AV. PRUEBA',
      'telefono': '0990000000',
      'comentario': '',
    },
  ],
};

Map<String, Object> _ot(String ot, String disp) => {
  'idordentrabajo': ot.substring(6),
  'ordentrabajo': ot,
  'estadoOT': 'O - PROCESANDO',
  'producto': 'VENT HUNTER RASTREO LITE EQUIPO',
  'grupo': 'MON - MONITOREO',
  'dispositivo': disp,
  'tipodispositivo': '001',
  'fechatrabajo': '04/09/2026',
  'horatrabajo': '9:28',
  'novedades': '',
  'observaciones': 'OBS',
};

final _op3 = {
  'results': [
    {'idservicio': '001', 'nombreservicio': 'APERTURA DE SEGUROS'},
    {'idservicio': '002', 'nombreservicio': 'PARALIZACION DE VEHICULO'},
  ],
};

final _op4 = {
  'results': [
    {'codigo': 0, 'descripcion': 'NINGUN'},
    {'codigo': 'DISP1', 'descripcion': 'MON - DISP1'},
    {'codigo': 'DISP2', 'descripcion': 'LOJ - DISP2'},
  ],
};

Map<String, Object> _op5(String serie) => {
  'results': [
    {
      'tipo': '002',
      'serie': serie,
      'unidad': 'CALAMP',
      'modelo': 'LMU2630',
      'vid': 'V1',
      'ip': '10.0.0.1',
      'simcard': '8959',
      'ubicacion': '32',
      'servidor': 'S1',
      'firmware': 'F1',
      'script': 'SC1',
      'apn': 'internet',
    },
  ],
};

final _sinIncidencias = {
  'statusCode': 400,
  'isSuccess': false,
  'messages': ['Error, No se existen datos, Verificar'],
  'result': null,
};

UserSession _sesion() => UserSession(
  token: 't',
  usuario: 'tecnico',
  nombre: 'TECNICO DE PRUEBA',
  rol: 'T',
  pantallas: RolePermissions.pantallasDe('T')!,
  subsidiaria: Subsidiaria.ecuador,
  usuarioId: '5001',
);

WorkOrder _w({String ot = 'OT0000100001', String idOs = '200001'}) => WorkOrder(
  ot: ot,
  os: 'OS1099000001',
  tipoTrabajo: '001 - INST. DISPOSITIVO',
  productos: 'PRODUCTO DE LA FILA',
  concesionario: '',
  idOrdenServicio: idOs,
);

void main() {
  group('ChequeoFormMapper', () {
    test('opción 1 → vehículo y cliente', () {
      final o = ChequeoFormMapper.orden(jsonEncode(_op1), _w());
      expect(o.vehicle.placa, 'ABC-1234');
      expect(o.vehicle.modelo, 'RIO LX');
      expect(o.vehicle.tipo, 'SEDAN');
      expect(o.client.name, 'CLIENTE DE PRUEBA S.A.');
      expect(o.client.telefono, '0990000000');
      expect(o.anio, '2015');
      expect(o.idOrdenServicio, '200001');
    });

    test('opción 1 sin filas: usa la fila de la O/T', () {
      final o = ChequeoFormMapper.orden({'results': []}, _w());
      expect(o.os, 'OS1099000001');
    });

    test('opción 2 → solo la O/T pedida', () {
      final data = {
        'results': [_ot('OT0000100001', 'DISP1'), _ot('OT0000100002', '')],
      };
      final t = ChequeoFormMapper.trabajo(data, 'OT0000100001')!;
      expect(t.estado, 'O - PROCESANDO');
      expect(t.dispositivo, 'DISP1');
      expect(ChequeoFormMapper.trabajo(data, 'OT0000999999'), isNull);
      expect(ChequeoFormMapper.trabajos(data).map((t) => t.ot),
          ['OT0000100001', 'OT0000100002']);
    });

    test('opción 4 sin "NINGUN" (código numérico 0)', () {
      final d = ChequeoFormMapper.dispositivos(_op4);
      expect(d.map((i) => i.codigo), ['DISP1', 'DISP2']);
    });

    test('opción 5 → DeviceInfo con la descripción del combo', () {
      final d = ChequeoFormMapper.dispositivo(_op5('DISP1'), 'MON - DISP1')!;
      expect(d.dispositivo, 'MON - DISP1');
      expect(d.serie, 'DISP1');
      expect(d.simCard, '8959');
      expect(ChequeoFormMapper.dispositivo({'results': []}, 'x'), isNull);
    });

    test('estados con código: "results" (Netsuite) y "respuesta"', () {
      final disp = ChequeoFormMapper.estados({
        'results': [
          {'codigo': '1', 'descripcion': '001 - INSTALADO'},
        ],
      });
      expect(disp.single.codigo, '1');
      expect(disp.single.descripcion, '001 - INSTALADO');
      final orden = ChequeoFormMapper.estados({
        'respuesta': [
          {'codigo': 'S', 'descripcion': 'ASIGNADO '},
          {'codigo': '', 'descripcion': 'SIN CODIGO'},
        ],
      });
      expect(orden.map((e) => (e.codigo, e.descripcion)), [('S', 'ASIGNADO')]);
    });

    test('incidencias: una línea por fila con sus valores', () {
      expect(
        ChequeoFormMapper.incidencias({
          'results': [
            {'fecha': '01/09/2026', 'descripcion': 'Sin señal', 'vacio': ''},
          ],
        }),
        ['01/09/2026 · Sin señal'],
      );
    });

    test('incidencias: envoltorio "result" y {} sin detalle', () {
      expect(
        ChequeoFormMapper.incidencias({
          'statusCode': 200,
          'result': [
            {'descripcion': 'Equipo apagado'},
          ],
        }),
        ['Equipo apagado'],
      );
      expect(ChequeoFormMapper.incidencias('{}'), isEmpty);
      expect(ChequeoFormMapper.incidenciasSinDetalle('{}'), isTrue);
      expect(ChequeoFormMapper.incidenciasSinDetalle(null), isFalse);
      expect(ChequeoFormMapper.incidenciasSinDetalle({'results': []}), isFalse);
    });
  });

  group('ApiTallerRepository · formulario de Chequeo', () {
    late List<http.Request> log;
    late Map<String, http.Response Function(http.Request)> rutas;
    UserSession? sesion;

    ApiTallerRepository repo() {
      final client = MockClient((req) async {
        log.add(req);
        if (req.url.path.endsWith('/Login')) {
          return _json({'usuario': 'svc', 'token': 'tok'});
        }
        for (final e in rutas.entries) {
          if (req.url.path.endsWith('/${e.key}')) return e.value(req);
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
        'ConsultaOrdenes': (req) => switch (req.url.queryParameters['opcion']) {
          '1' => _texto(_op1),
          '2' => _texto({
            'results': [_ot('OT0000100001', 'DISP2')],
          }),
          '3' => _texto(_op3),
          '4' => _texto(_op4),
          '5' => _texto(_op5(req.url.queryParameters['dispositivo']!)),
          _ => http.Response('', 404),
        },
        'ConsultasGeneralesNetsuite': (_) => _texto({
          'results': [
            {'codigo': '1', 'descripcion': '001 - INSTALADO'},
            {'codigo': '2', 'descripcion': '002 - DESINSTALADO'},
          ],
        }),
        'ConsultasGenerales': (_) => _json({
          'respuesta': [
            {'codigo': 'S', 'descripcion': 'ASIGNADO'},
            {'codigo': 'I', 'descripcion': 'FINALIZADO'},
          ],
        }),
        'ConsultarIncidencias': (_) => _json(_sinIncidencias, 400),
      };
    });

    test('carga todo con el idOrdenServicio y la sesión', () async {
      final d = await repo().fetchDetalleChequeo(_w());
      expect(d.orden.vehicle.placa, 'ABC-1234');
      expect(d.trabajo!.estado, 'O - PROCESANDO');
      expect(d.servicios.map((s) => s.name), [
        'APERTURA DE SEGUROS',
        'PARALIZACION DE VEHICULO',
      ]);
      expect(d.dispositivos, hasLength(2));
      expect(d.estadosDispositivo.map((e) => e.codigo), ['1', '2']);
      expect(d.estadosOrden.map((e) => (e.codigo, e.descripcion)), [
        ('S', 'ASIGNADO'),
        ('I', 'FINALIZADO'),
      ]);

      final ordenes = llamadasA('ConsultaOrdenes');
      expect(ordenes.map((r) => r.url.queryParameters['opcion']).toSet(), {
        '1',
        '2',
        '3',
        '4',
        '5',
      });
      for (final r in ordenes) {
        expect(r.url.queryParameters['ordenServicio'], '200001');
        expect(r.url.queryParameters['subsidiaria'], '2');
      }
      expect(
        llamadasA('ConsultasGeneralesNetsuite').single.url.queryParameters,
        {'opcionWs': '7', 'subsidiaria': '2'},
      );
      final generales = llamadasA('ConsultasGenerales').single;
      expect(generales.url.queryParameters['opcionWs'], '3');
      expect(generales.url.queryParameters['usuario'], '5001');
    });

    test('opción 5 con el dispositivo de la O/T (opción 2)', () async {
      final d = await repo().fetchDetalleChequeo(_w());
      final op5 = llamadasA(
        'ConsultaOrdenes',
      ).where((r) => r.url.queryParameters['opcion'] == '5').single;
      expect(op5.url.queryParameters['dispositivo'], 'DISP2');
      expect(d.dispositivo!.dispositivo, 'LOJ - DISP2');
    });

    test('incidencias: 400 "No se existen datos" = lista vacía', () async {
      final d = await repo().fetchDetalleChequeo(_w());
      expect(d.incidencias, isEmpty);
      expect(d.incidenciasSinDetalle, isFalse);
    });

    test('incidencias: 200 {} = hay incidencias sin detalle', () async {
      rutas['ConsultarIncidencias'] = (_) => _json({});
      final d = await repo().fetchDetalleChequeo(_w());
      expect(d.incidencias, isEmpty);
      expect(d.incidenciasSinDetalle, isTrue);
    });

    test('incidencias: otro 400 sí es un error', () async {
      rutas['ConsultarIncidencias'] = (_) => _json({
        'messages': ['Parámetro inválido'],
      }, 400);
      await expectLater(
        repo().fetchDetalleChequeo(_w()),
        throwsA(isA<ApiException>()),
      );
    });

    test('sin idOrdenServicio: avisa y no llama a ConsultaOrdenes', () async {
      await expectLater(
        repo().fetchDetalleChequeo(_w(idOs: '')),
        throwsA(isA<ApiException>()),
      );
      expect(llamadasA('ConsultaOrdenes'), isEmpty);
    });

    test('Grabatrabajos: HTTP 200 con "Error…" dentro es un fallo', () async {
      rutas['Grabatrabajos'] = (_) => _texto({
        'results': {
          'results': [
            {
              'id': 0,
              'mensaje':
                  'Error al procesar la orden de trabajo-Ha ingresado un valor '
                  'de campo no válido 1617 para el siguiente campo: '
                  'custrecord_ht_ot_tecnicoasignacion',
            },
          ],
        },
      });
      await expectLater(
        repo().guardarChequeo({'idtecnico': '1617'}),
        throwsA(
          isA<ApiException>().having(
            (e) => e.message,
            'msg',
            startsWith('Error al procesar la orden de trabajo'),
          ),
        ),
      );
    });

    test(
      'GrabaIncidencia: GET con la query de Android (Novedad › Grabar)',
      () async {
        rutas['GrabaIncidencia'] = (_) => _json('OK');
        final q = ChequeoMapper.grabaIncidencia(
          novedad: const Novedad(codigo: '6', descripcion: 'Accesorio'),
          observacion: 'prueba',
          w: _w(),
          usuarioNet: '2650',
          subsidiaria: '2',
          latitud: '-2.15',
          longitud: '-79.89',
        );
        expect(await repo().grabarIncidencia(q), 'OK');
        final req = llamadasA('GrabaIncidencia').single;
        expect(req.method, 'GET');
        expect(req.url.queryParameters, {
          'id1': '6',
          'id2': 'prueba', // texto de Observación
          'ordenServicio': '200001', // id interno
          'usuario': '2650',
          'latitud': '-2.15',
          'longitud': '-79.89',
          'turnoId': '0',
          'subsidiaria': '2',
        });
      },
    );

    test('Foto del chequeo: POST ImagentoServer (FotoDTO) con origen CHE',
        () async {
      rutas['ImagentoServer'] = (_) => _json([
        {'cODIGO': '1', 'mENSAJE': 'Imagen guardada en el servidor'},
      ]);
      await repo().enviarFotoChequeo(
        orden: '200001',
        usuario: '5001',
        subsidiaria: '2',
        base64: 'QU+/D=',
      );
      final req = llamadasA('ImagentoServer').single;
      expect(req.method, 'POST');
      expect(jsonDecode(req.body), {
        'orden': '200001',
        'usuario': '5001',
        'archivobit': 'QU+/D=', // la cadena base64 completa, tal cual
        'origen': 'CHE',
        'subsidiaria': '2',
      });
    });

    test('EnviarEmailFoto: GET con la O/T y las coordenadas',
        () async {
      rutas['EnviarEmailFoto'] = (_) => _json('OK');
      final q = ChequeoMapper.emailFoto(
        w: _w(),
        usuario: '5001',
        subsidiaria: '2',
        latitud: '-2.15',
        longitud: '-79.89',
      );
      expect(await repo().enviarEmailFoto(q), 'OK');
      final req = llamadasA('EnviarEmailFoto').single;
      expect(req.method, 'GET');
      expect(req.url.queryParameters, {
        'ordenServicio': '200001',
        'usuario': '5001',
        'latitud': '-2.15',
        'longitud': '-79.89',
        'ordentrabajo': 'OT0000100001',
        'subsidiaria': '2',
      });
    });

    test('RutaDocumentoFirma: query de la spec 009 y la URL del acta', () async {
      rutas['RutaDocumentoFirma'] = (_) => _texto({
        'results': [
          {
            'RUTA':
                'https://www.hunteronline.com.ec/IMGCOTIZADORWEB/GUIARECEPCION/'
                'Acta_Recepción_Vehículo_645107_OS_OS1099000001.pdf',
          },
        ],
      });
      final w = WorkOrder(
        ot: 'OT0000100001',
        os: 'OS1099000001',
        tipoTrabajo: '',
        productos: '',
        concesionario: '',
        idVehiculo: '645107',
      );
      final url = await repo().fetchRutaActa(w);
      expect(
        url,
        endsWith('Acta_Recepción_Vehículo_645107_OS_OS1099000001.pdf'),
      );
      expect(llamadasA('RutaDocumentoFirma').single.url.queryParameters, {
        'vehiculo': '645107',
        // Con "OS": el PDF se llama …_OS_OS1099000001.pdf.
        'orden': 'OS1099000001',
        'tipo': 'RECEP',
        'subsidiaria': '2',
      });
    });

    test('RutaDocumentoFirma del acta de entrega: tipo REVEH, orden sin "OS" '
        'y el código del vehículo', () async {
      rutas['RutaDocumentoFirma'] = (_) => _texto({
        'results': [
          {'RUTA': 'https://ejemplo/Acta_Entrega.pdf'},
        ],
      });
      final fila = SalidaRow(
        order: RecepcionMapper.orden({
          'ordenservicio': 'OS1025141933',
          'idVehiculo': '1046750',
        }),
        taller: '',
        entregaCliente: '',
        stage: OrderStage.control,
      );
      expect(await repo().fetchRutaActaEntrega(fila),
          'https://ejemplo/Acta_Entrega.pdf');
      expect(llamadasA('RutaDocumentoFirma').single.url.queryParameters, {
        'vehiculo': '1046750',
        // Sin "OS", como en GenerarEntregaVehiculo, que crea
        // Acta_Entrega_Vehiculo_…_OS_1025141933.pdf.
        'orden': '1025141933',
        'tipo': 'REVEH',
        'subsidiaria': '2',
      });
    });

    test('RutaDocumentoFirma sin filas: ruta vacía', () async {
      rutas['RutaDocumentoFirma'] = (_) => _texto({'results': []});
      expect(await repo().fetchRutaActa(_w()), isEmpty);
    });

    test('elegir otro dispositivo consulta la opción 5', () async {
      final d = await repo().fetchDispositivoChequeo(
        _w(),
        const ItemCombo(codigo: 'DISP1', descripcion: 'MON - DISP1'),
      );
      expect(d!.serie, 'DISP1');
      expect(
        llamadasA('ConsultaOrdenes').single.url.queryParameters['dispositivo'],
        'DISP1',
      );
    });
  });

  test('modo demo: datos de ejemplo con catálogos', () async {
    final d = await const MockTallerRepository().fetchDetalleChequeo(_w());
    expect(d.servicios, isNotEmpty);
    expect(d.estadosOrden, isNotEmpty);
    expect(d.dispositivo, isNotNull);
  });

  group('ChequeoFormState · estados y GPS', () {
    late TallerRepository anterior;

    setUp(() {
      anterior = Repositories.taller;
      Repositories.taller = const MockTallerRepository();
    });
    tearDown(() => Repositories.taller = anterior);

    test('guarda el código del estado elegido y va en Grabatrabajos', () async {
      final f = ChequeoFormState(
        workOrder: _w(),
        conNovedad: false,
        leerUbicacion: () async => (latitud: '-2.1', longitud: '-79.8'),
      );
      await f.cargar();
      final estado = f.estadosOrden.last;
      f.setEstadoOrden(estado.descripcion);
      expect(f.ots.single.estado?.codigo, estado.codigo);
      expect(f.dto()['estadotrabajo'], estado.codigo);
    });

    test('idtecnico: el asignado a la O/T; sin técnico va vacío, no el '
        'supervisor que graba', () async {
      final anteriorSesion = Repositories.session;
      addTearDown(() => Repositories.session = anteriorSesion);
      Repositories.session = UserSession(
        token: 't',
        usuario: 'u',
        nombre: 'N',
        rol: 'S',
        pantallas: RolePermissions.pantallasDe('S')!,
        subsidiaria: Subsidiaria.ecuador,
        usuarioId: '1617',
        usuarioNet: '2650',
      );
      final sinTecnico = ChequeoFormState(workOrder: _w(), conNovedad: false);
      expect(sinTecnico.dto()['idtecnico'], isEmpty);
      expect(sinTecnico.dto()['idsupervisor'], '2650');

      final asignada = _w()
        ..tecnico = const Technician(code: '2402', name: 'HECTOR ALAY');
      final conTecnico = ChequeoFormState(workOrder: asignada, conNovedad: false);
      expect(conTecnico.dto()['idtecnico'], '2402');
    });

    test('sin comentario escrito va "Sin comentario", no el de la O/T',
        () async {
      final ot = WorkOrder(
        ot: 'OT0000100001',
        os: 'OS1099000001',
        tipoTrabajo: '',
        productos: '',
        concesionario: '',
        comentario: 'ok',
        idOrdenServicio: '200001',
      );
      final f = ChequeoFormState(
        workOrder: ot,
        conNovedad: false,
        leerUbicacion: () async => (latitud: '-2.1', longitud: '-79.8'),
      );
      await f.cargar();
      expect(f.dto()['comentario'], 'Sin comentario');

      f.setComentarioOrden('   ');
      expect(f.dto()['comentario'], 'Sin comentario');

      f.setComentarioOrden(' Instalado sin novedad ');
      expect(f.dto()['comentario'], 'Instalado sin novedad');
    });

    test('Finalizar: solo con los datos de vehículo y cliente cargados',
        () async {
      final sinDatos = ChequeoFormState(workOrder: _w(), conNovedad: false);
      await sinDatos.cargar();
      expect(sinDatos.faltaParaFinalizar, contains('vehículo'));

      final conDatos = WorkOrder(
        ot: 'OT0000100001',
        os: 'OS1099000001',
        tipoTrabajo: '',
        productos: '',
        concesionario: '',
        cliente: 'CLIENTE PRUEBA',
        vehiculo: 'PLC.:ABC-1234 MOT.:MOT123 CHA.:CHA123',
        idOrdenServicio: '200001',
      );
      final f = ChequeoFormState(workOrder: conDatos, conNovedad: false);
      expect(f.faltaParaFinalizar, isNotNull); // aún no carga
      await f.cargar();
      expect(f.faltaParaFinalizar, isNull);

      Repositories.taller = _FallaDetalle();
      final g = ChequeoFormState(workOrder: _w(), conNovedad: false);
      await g.cargar();
      expect(g.faltaParaFinalizar, contains('No se cargaron'));
    });

    test('si falla el catálogo de Motivo, el resto del formulario carga',
        () async {
      Repositories.taller = _FallaCatalogo();
      final f = ChequeoFormState(workOrder: _w(), conNovedad: false);
      await f.cargar();
      expect(f.estadosOrden, isNotEmpty);
      expect(f.catalogoMotivo, isEmpty);
      expect(f.error, isNull, reason: 'el formulario cargó bien');
      expect(f.errorCatalogo, contains('motivos'));

      // Reintentar solo el catálogo (sin recargar el formulario).
      Repositories.taller = const MockTallerRepository();
      await f.cargarCatalogoMotivo();
      expect(f.catalogoMotivo, isNotEmpty);
      expect(f.errorCatalogo, isNull);
    });

    test('fotos: avance y Finalizar cuentan solo las subidas', () {
      final f = ChequeoFormState(workOrder: _w(), conNovedad: false);
      final a = PhotoItem(bytes: Uint8List.fromList([1, 2, 3]));
      final b = PhotoItem(bytes: Uint8List.fromList([4, 5, 6]));
      f.fotos.addAll([a, b]);
      final sinSubir = f.avance;
      expect(f.fotosSinSubir, 2);
      a.enviada = true;
      expect(f.fotosSinSubir, 1);
      expect(f.avance, greaterThan(sinSubir));
      expect(identical(a.base64, a.base64), isTrue); // se codifica una vez
    });

    test('chequeo por OS: cada O/T con su Estado y Comentario; un '
        'Grabatrabajos por cada una', () async {
      WorkOrder ot(String n) => WorkOrder(
            ot: 'OT000010000$n',
            os: 'OS1099000001',
            tipoTrabajo: '',
            productos: 'PRODUCTO $n',
            concesionario: '',
            idOrdenServicio: '200001',
            idOrdenTrabajo: '10000$n',
          );
      final f = ChequeoFormState(
        workOrder: ot('2'),
        conNovedad: false,
        ordenes: [ot('1'), ot('2'), ot('3')],
      );
      await f.cargar();
      expect(f.ots.map((o) => o.workOrder.ot),
          ['OT0000100001', 'OT0000100002', 'OT0000100003']);

      final ultimo = f.estadosOrden.last.descripcion;
      final o2 = f.ots[1];
      f
        ..setEstadoOrden(ultimo, o2)
        ..setComentarioOrden('OT 2', o2);
      expect(f.ots[0].comentario, '', reason: 'cada O/T con lo suyo');
      f
        ..vehiculoDatosCorrectos = true
        ..clienteDatosCorrectos = true;
      expect(f.puedeGrabar, isTrue,
          reason: 'Ordenes ya no tiene Datos Correctos');

      final dtos = [for (final o in f.pendientes) f.dto(o)];
      expect(dtos.map((d) => d['ordentrabajo']),
          ['OT0000100001', 'OT0000100002', 'OT0000100003']);
      expect(dtos[1]['idordentrabajo'], '100002');
      expect(dtos[1]['comentario'], 'OT 2');
      expect(dtos[1]['estadotrabajo'], f.estadosOrden.last.codigo);
      expect(dtos[0]['comentario'], 'Sin comentario');

      f.ots[0].grabada = true;
      expect(f.pendientes.map((o) => o.workOrder.ot),
          ['OT0000100002', 'OT0000100003']);
    });

    test('tipo del dispositivo por el prefijo, como Android', () {
      expect(ChequeoFormMapper.tipoPorPrefijo('LOJ - 1000001'), '001');
      expect(ChequeoFormMapper.tipoPorPrefijo('mon - 4634238459'), '002');
      expect(ChequeoFormMapper.tipoPorPrefijo('SIM - 8934'), '003');
      expect(ChequeoFormMapper.tipoPorPrefijo('XYZ - 1'), '000');
    });

    test('Dispositivo: se elige la Orden y su dispositivo solo se muestra; '
        'el switch lo asigna y Finalizar lo exige', () async {
      final repo = _DosDispositivos();
      Repositories.taller = repo;
      WorkOrder ot(String n) => WorkOrder(
            ot: 'OT000010000$n',
            os: 'OS1099000001',
            tipoTrabajo: '',
            productos: '',
            concesionario: '',
            cliente: 'CLIENTE',
            vehiculo: 'PLC.:ABC-1234',
            idOrdenServicio: '200001',
            idOrdenTrabajo: '10000$n',
          );
      final f = ChequeoFormState(
        workOrder: ot('1'),
        conNovedad: false,
        ordenes: [ot('1'), ot('2'), ot('3')], // la 3 no tiene dispositivo
      );
      await f.cargar();
      expect(f.dispositivoSel, isNull);
      expect(f.ordenDispositivo, isNull);
      expect(
        [for (final o in f.ordenesConDispositivo) o.workOrder.ot],
        ['OT0000100001', 'OT0000100002'],
        reason: 'la OT sin dispositivo no aparece',
      );
      expect(f.otsSinDispositivo, ['OT0000100001', 'OT0000100002']);
      expect(f.faltaParaAsignar, 'Selecciona la orden.');

      // OT 1 → su dispositivo MON - DISP1 (rastreo).
      await f.elegirOrdenDispositivo('OT0000100001');
      expect(f.dispositivoSel?.descripcion, 'MON - DISP1');
      expect(f.tipoDispositivo, '002');
      expect(f.ubicacion, '10', reason: 'la del servidor');
      expect(f.reglaDispositivo.vidIpEditables, isTrue, reason: 'acción 011');
      f.setEstadoDispositivo('002 - RETIRADO');
      expect(f.faltaParaAsignar, isNull);
      f.asignarDispositivo();
      expect(f.dispositivoAsignado, isTrue);

      // OT 2 → su dispositivo LOJ - DISP2; sin Ubicación no se asigna.
      await f.elegirOrdenDispositivo('OT0000100002');
      expect(f.dispositivoSel?.codigo, 'DISP2');
      expect(f.tipoDispositivo, '001');
      expect(f.reglaDispositivo.estadoEditable, isTrue,
          reason: '011 no vale para el tipo 001: decide la 003');
      expect(f.dispositivoAsignado, isFalse);
      expect(f.faltaParaAsignar, 'Debe ingresar la ubicación.');
      f.ubicacion = '20';
      f.asignarDispositivo();
      expect(f.otsSinDispositivo, isEmpty);
      expect(repo.pedidos, ['DISP1', 'DISP2']);

      final d1 = f.dto(f.ots[0]);
      final d2 = f.dto(f.ots[1]);
      expect((d1['serie'], d1['ubicacion'], d1['estadodispositivo']),
          ('DISP1', '10', '2'));
      expect((d2['serie'], d2['ubicacion'], d2['estadodispositivo']),
          ('DISP2', '20', '1'));

      // 3 de la OS + 2 por O/T + 1 por cada O/T con dispositivo = 11.
      expect(f.avance, (2 / 11 * 100).round());
      f
        ..setVehiculoCorrecto(true)
        ..setClienteCorrecto(true)
        ..setEstadoOrden('FINALIZADO', f.ots[0]);
      expect(f.avance, (5 / 11 * 100).round());

      // Apagar el switch quita la asignación.
      f.quitarDispositivo();
      expect(f.otsSinDispositivo, ['OT0000100002']);
      expect(f.dto(f.ots[1])['serie'], 'DISP2', reason: 'el de su fila');
      expect(f.dto(f.ots[1])['ubicacion'], '');
    });

    test('dispositivo SIM: no consulta ni muestra datos (como Android)',
        () async {
      final repo = _DosDispositivos(sim: true);
      Repositories.taller = repo;
      final f = ChequeoFormState(workOrder: _w(), conNovedad: false);
      await f.cargar();
      await f.elegirOrdenDispositivo(_w().ot);
      expect(f.dispositivoSel?.descripcion, 'SIM - 8934');
      expect(f.muestraDatosDispositivo, isFalse);
      expect(repo.pedidos, isEmpty);
      expect(f.faltaParaAsignar, isNull, reason: 'sin Ubicación que pedir');
    });

    test('al recargar, los editables cambian de revisión', () async {
      final f = ChequeoFormState(workOrder: _w(), conNovedad: false);
      await f.cargar();
      final r1 = f.revisionEditables;
      f.ubicacion = 'escrita a mano';
      await f.cargar(); // Reintentar
      expect(f.revisionEditables, greaterThan(r1));
      expect(f.ubicacion, isNot('escrita a mano'));
    });

    test('GPS: guarda latitud y longitud leídas', () async {
      final f = ChequeoFormState(
        workOrder: _w(),
        conNovedad: false,
        leerUbicacion: () async => (latitud: '-2.18', longitud: '-79.88'),
      );
      expect(f.latitud, isEmpty);
      await f.leerUbicacion();
      expect((f.latitud, f.longitud), ('-2.18', '-79.88'));
      expect(f.errorUbicacion, isNull);
      expect(f.dto()['latitud'], '-2.18');
      expect(f.dto()['longitud'], '-79.88');
    });

    test('GPS: sin permiso deja el motivo y no inventa coordenadas', () async {
      final f = ChequeoFormState(
        workOrder: _w(),
        conNovedad: false,
        leerUbicacion: () async =>
            throw const UbicacionException('Sin permiso de ubicación'),
      );
      await f.leerUbicacion();
      expect(f.latitud, isEmpty);
      expect(f.errorUbicacion, 'Sin permiso de ubicación');
    });
  });

  group('Dispositivo según Android (poblar_datos_dispositivo)', () {
    test('opción 5 tipo 001 (OT0000172580): Activación, Respuesta y tipo', () {
      final d = ChequeoFormMapper.dispositivo({
        'results': [
          {
            'tipo': '001',
            'serie': '13C02E3',
            'activacion': '59F7617',
            'respuesta': 'QQAS3',
            'ubicacion': '',
          },
        ],
      }, 'LOJ - 13C02E3')!;
      expect(d.esLoJack, isTrue);
      expect((d.activacion, d.respuesta), ('59F7617', 'QQAS3'));
      expect(d.noParametrizado, isFalse);
    });

    test('opción 2: accion y entregaDirecta de cada fila', () {
      final a = ChequeoFormMapper.acciones({
        'results': [
          {'accion': '001'},
          {'accion': '002', 'EntregaDirecta': 'S'},
        ],
      });
      expect([for (final x in a) (x.accion, x.entregaDirecta)], [
        ('001', false),
        ('002', true),
      ]);
    });

    ReglaDispositivo regla(String accion, String tipo, {bool directa = false}) =>
        ReglaDispositivo.de(
            [AccionTrabajo(accion: accion, entregaDirecta: directa)], tipo);

    test('Estado: visible/editable por acción', () {
      expect(regla('001', '001').estadoVisible, isTrue);
      expect(regla('001', '001').estadoEditable, isFalse);
      expect(regla('002', '001').estadoEditable, isFalse);
      expect(regla('002', '001', directa: true).estadoEditable, isTrue);
      expect(regla('003', '002').estadoEditable, isTrue);
      expect(regla('006', '002').estadoEditable, isTrue);
      expect(regla('009', '001').estadoVisible, isFalse); // desconocida
      expect(regla('011', '001').estadoVisible, isFalse); // solo tipo 002
      final r011 = regla('011', '002');
      expect((r011.estadoVisible, r011.estadoEditable, r011.vidIpEditables),
          (true, false, true));
    });

    test('sin acciones (lista vacía): Estado oculto', () {
      final r = ReglaDispositivo.de(const [], '002');
      expect((r.estadoVisible, r.estadoEditable, r.vidIpEditables),
          (false, false, false));
    });

    test('decide la primera acción conocida (como el for de Android)', () {
      final r = ReglaDispositivo.de(const [
        AccionTrabajo(accion: '009'), // desconocida: sigue
        AccionTrabajo(accion: '003'),
        AccionTrabajo(accion: '001'),
      ], '001');
      expect(r.estadoEditable, isTrue); // 003, no 001
    });

    test('tipo 002 con ip o simcard "0": no parametrizado', () {
      const d = DeviceInfo(
          dispositivo: '', serie: '', unidad: '', modelo: '', vid: '',
          ip: '0', simCard: '123', ubicacion: '', servidor: '',
          firmware: '', script: '', apn: '', tipo: '002');
      expect(d.noParametrizado, isTrue);
    });
  });

  group('Cuerpos de los POST nuevos', () {
    test('Grabatrabajos: los 21 campos, lo desconocido vacío', () {
      final d = ChequeoFormMapper.grabaTrabajos(
        usuario: '5001',
        supervisor: '2650',
        tecnico: '2402',
        ubicacion: '100',
        subsidiaria: '2',
        idOrdenServicio: '200001',
        idOrdenTrabajo: '100001',
        ordenTrabajo: 'OT0000100001',
        serie: 'DISP1',
        estadoDispositivo: '1',
        estadoTrabajo: 'I',
        comentario: 'ok',
        latitud: '-2.1',
        longitud: '-79.8',
      );
      expect(d, hasLength(21));
      expect(d['idtecnico'], '2402'); // código de Netsuite, no usuarioId
      expect(d['idsupervisor'], '2650');
      expect(d['ubicacion'], '100');
      expect(d['usuario'], '5001');
      expect(d['estadodispositivo'], '1');
      expect(d['estadotrabajo'], 'I');
      expect(d['ordenservicio'], '200001');
      expect(d['idordentrabajo'], '100001');
      for (final k in ['servicio', 'servcomentario', 'sensors']) {
        expect(d[k], isEmpty, reason: k);
      }
    });

    test('Técnico y supervisor van con su código de Netsuite', () {
      UserSession sesion(String rol) => UserSession(
        token: 't',
        usuario: 'u',
        nombre: 'N',
        rol: rol,
        pantallas: RolePermissions.pantallasDe(rol)!,
        subsidiaria: Subsidiaria.ecuador,
        usuarioId: '1617',
        usuarioNet: '2650',
      );
      final asignada = _w()
        ..tecnico = const Technician(code: '2402', name: 'HECTOR ALAY');
      final s = sesion('S');
      expect(ChequeoFormMapper.tecnicoNetsuite(asignada, s), '2402');
      expect(ChequeoFormMapper.tecnicoNetsuite(_w(), s), '2650');
      expect(ChequeoFormMapper.supervisorNetsuite(s), '2650');
      expect(ChequeoFormMapper.supervisorNetsuite(sesion('T')), isEmpty);
    });

    test('RecepcionDocumentoTecnico: los 10 campos confirmados', () {
      final w = WorkOrder(
        ot: 'OT0000100001',
        os: 'OS1099000001',
        tipoTrabajo: '',
        productos: '',
        concesionario: '',
        identificacion: '0900000001',
        idOrdenServicio: '200001',
        idCliente: '300001',
        idTaller: '10',
        idVehiculo: '1046750',
      );
      final d = ChequeoFormMapper.recepcionTecnico(
        usuario: '5001',
        subsidiaria: '2',
        w: w,
        comentario: 'Rayón en la puerta',
      );
      expect(
        d,
        hasLength(10),
      ); // campos de Android + vehiculo y orden (spec 010)
      expect(d['vehiculo'], '1046750');
      expect(d['orden'], 'OS1099000001');
      expect(d['opcion'], '7');
      expect(d['ordenNet'], '200001');
      expect(d['clienteNet'], '300001');
      expect(d['cliente'], '0900000001');
      expect(d['taller'], '10');
      expect(d['comentario'], 'Rayón en la puerta');
      expect(d.containsKey('odometro'), isFalse);
    });
  });

  group('recepcionado (spec 009)', () {
    Map<String, Object> fila(Object? valor) => {
      'ordenTrabajo': 'OT0000100001',
      'ordenservicio': 'OS1099000001',
      'recepcionado': ?valor,
    };

    test('true / false de ConsultaData', () {
      expect(AsignacionMapper.ordenTrabajo(fila(true)).recepcionado, isTrue);
      expect(AsignacionMapper.ordenTrabajo(fila(false)).recepcionado, isFalse);
      expect(
        AsignacionMapper.ordenTrabajo(fila('false')).recepcionado,
        isFalse,
      );
    });

    test('sin el campo (ConsultaSupervisor): se asume recepcionada', () {
      expect(AsignacionMapper.ordenTrabajo(fila(null)).recepcionado, isTrue);
    });
  });

  group('ResultadoChequeo (qué hace el listado al volver)', () {
    test('solo FINALIZADO se verifica volviendo a consultar', () {
      expect(
        const ResultadoChequeo(estado: 'FINALIZADO', respuesta: '').finalizado,
        isTrue,
      );
      expect(
        const ResultadoChequeo(estado: ' finalizado ', respuesta: '')
            .finalizado,
        isTrue,
      );
      for (final e in ['ASIGNADO', 'INSTALADO', 'EN PROCESO', '']) {
        expect(
          ResultadoChequeo(estado: e, respuesta: '').finalizado,
          isFalse,
          reason: e,
        );
      }
    });

    test('mensaje: el "mensaje" de la respuesta del servidor', () {
      const r = ResultadoChequeo(
        estado: 'ASIGNADO',
        respuesta:
            '{"results":{"results":[{"id":1,"mensaje":"Orden actualizada"}]}}',
      );
      expect(r.mensaje, 'Orden actualizada');
    });

    test('mensaje: sin "mensaje", el texto tal cual; vacío, uno genérico', () {
      expect(
        const ResultadoChequeo(estado: 'ASIGNADO', respuesta: ' OK ').mensaje,
        'OK',
      );
      expect(
        const ResultadoChequeo(estado: 'ASIGNADO', respuesta: '').mensaje,
        'Chequeo grabado.',
      );
    });
  });
}

/// Demo cuyo catálogo de Motivo falla (el resto carga bien).
class _FallaCatalogo extends MockTallerRepository {
  @override
  Future<List<Novedad>> fetchNovedadesChequeo() =>
      Future.error(const ApiException('Sin catálogo'));
}

/// Demo cuyo detalle del chequeo falla (sin datos de vehículo ni cliente).
class _FallaDetalle extends MockTallerRepository {
  @override
  Future<DetalleChequeo> fetchDetalleChequeo(WorkOrder w) =>
      Future.error(const ApiException('Sin conexión'));
}

/// OS con dos O/T de dispositivos distintos: DISP1 (tipo 002, acción 011) y
/// DISP2 (tipo 001, acción 003). Cuenta las consultas de la opción 5.
class _DosDispositivos extends MockTallerRepository {
  _DosDispositivos({this.sim = false});

  /// La OT 1 tiene una SIM (S1) en vez de DISP1.
  final bool sim;
  final pedidos = <String>[];

  static DeviceInfo _info(String serie, String tipo, String ubicacion) =>
      DeviceInfo(
        dispositivo: 'MON - $serie', serie: serie, unidad: '', modelo: '',
        vid: 'VID$serie', ip: '', simCard: '', ubicacion: ubicacion,
        servidor: '', firmware: '', script: '', apn: '', tipo: tipo);

  @override
  Future<DetalleChequeo> fetchDetalleChequeo(WorkOrder w) async =>
      DetalleChequeo(
        orden: ChequeoMapper.ordenDesdeOt(w),
        trabajo: const TrabajoOrden(ot: 'OT0000100001', dispositivo: 'DISP1'),
        trabajos: [
          TrabajoOrden(ot: 'OT0000100001', dispositivo: sim ? 'S1' : 'DISP1'),
          const TrabajoOrden(ot: 'OT0000100002', dispositivo: 'DISP2'),
        ],
        dispositivos: const [
          ItemCombo(codigo: 'DISP1', descripcion: 'MON - DISP1'),
          ItemCombo(codigo: 'S1', descripcion: 'SIM - 8934'),
          ItemCombo(codigo: 'DISP2', descripcion: 'LOJ - DISP2'),
        ],
        dispositivo: _info('DISP1', '002', '10'),
        estadosDispositivo: const [
          ItemCombo(codigo: '1', descripcion: '001 - INSTALADO'),
          ItemCombo(codigo: '2', descripcion: '002 - RETIRADO'),
        ],
        estadosOrden: const [
          ItemCombo(codigo: 'S', descripcion: 'ASIGNADO'),
          ItemCombo(codigo: 'F', descripcion: 'FINALIZADO'),
        ],
        acciones: const [
          AccionTrabajo(accion: '011'),
          AccionTrabajo(accion: '003'),
        ],
      );

  @override
  Future<DeviceInfo?> fetchDispositivoChequeo(WorkOrder w, ItemCombo d) async {
    pedidos.add(d.codigo);
    return d.codigo == 'DISP1'
        ? _info('DISP1', '002', '10')
        : _info(d.codigo, '001', '');
  }
}
