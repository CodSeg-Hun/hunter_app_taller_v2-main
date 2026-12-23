import 'package:flutter_test/flutter_test.dart';
import 'package:app_taller_lt/models/control_calidad.dart';
import 'package:app_taller_lt/repositories/api_client.dart';
import 'package:app_taller_lt/repositories/control_calidad_mapper.dart';

/// Spec 009 · Control de Calidad. Forma real de ConsultarDatosControlNetsuite
/// (OS1025141809 en Desa, 23/11/2026) con datos ficticios.
const _op1 =
    '{"results":[{"idordenservicio":"3400001","ordenservicio":"1025100001",'
    '"fecha":"29 JUNIO 2026","grupoTrabajo":"AM","item":"13139",'
    '"descripcion":"VENT AUTOMEKANO BY HUNTER EQUIPO","idusuariochequeo":"2001",'
    '"usuariochequeo":"E-0001 TECNICO PRUEBA","usuarioinstalacion":"",'
    '"idordentrabajo":"170001","ordentrabajo":"OT0000170001","estadoOT":"C",'
    '"accion":"001"}]}';

String _par(String sec, String par, String tpar, [String cal = '001']) =>
    '{"secuencial":"$sec","item":"13139","descripcion":"VENT","trabajo":"AME",'
    '"idordentrabajo":"170001","ordentrabajo":"OT0000170001","sucursal":"001",'
    '"par":"$par","cal":"$cal","grupoTrabajo":"AM","estado":"C",'
    '"accion":"001","tpar":"$tpar"}';

final _op2 = '{"results":[${_par('001', '001 - ADECUADO TIEMPO DE TRABAJO', 'TEC')},'
    '${_par('004', '004 - CORRECTA COLOCACIÓN DE DE PARTES Y PIEZAS', 'PRO')},'
    '${_par('009', '009 - CORRECTA UBICACION DE GPS', 'PRO')}]}';

const _op3 =
    '{"results":[{"idcliente":"700001","identificacion":"0900000001",'
    '"cliente":"CLIENTE PRUEBA","codigovehiculo":"1000001",'
    '"vehiculo":"PLC.:ABC-1234","producto":"AUTOMEKANO BY HUNTER",'
    '"tipotrabajo":"AME","trabajo":"AM","idserie":"1","serie":"860001",'
    '"idmodelo":"368","modelo":"GV-310 LAU","idmarca":"11","marca":"QUECLINK",'
    '"vid":"860001","ami":"N","script":"x"}]}';

void main() {
  group('ControlCalidadMapper', () {
    test('parámetros: número de OS sin "OS" y con subsidiaria', () {
      expect(
        ControlCalidadMapper.parametros(
          opcion: '1',
          os: 'OS1025100001',
          usuario: '1617',
          subsidiaria: '2',
          vehiculo: '1000001',
        ),
        {
          'ordenservicio': '1025100001',
          'vehiculo': '1000001',
          'usuario': '1617',
          'opcion': '1',
          'subsidiaria': '2',
        },
      );
    });

    test('opción 1: O/T chequeadas', () {
      final o = ControlCalidadMapper.ordenes(_op1).single;
      expect(o.idOrdenServicio, '3400001');
      expect(o.ordenTrabajo, 'OT0000170001');
      expect(o.estadoOT, 'C');
      expect(o.descripcion, 'VENT AUTOMEKANO BY HUNTER EQUIPO');
      expect(o.usuarioChequeo, 'E-0001 TECNICO PRUEBA');
    });

    test('opción 2: parámetros con tipo y calificación por defecto', () {
      final ps = ControlCalidadMapper.parametrosCalificar(_op2);
      expect(ps.map((p) => p.secuencial), ['001', '004', '009']);
      expect(ps.first.esTecnico, isTrue);
      expect(ps[1].esTecnico, isFalse);
      // El "001" fijo del RESTlet se ignora: empiezan sin elegir.
      expect(ps.every((p) => p.cal.isEmpty), isTrue);
    });

    test('varias O/T (OS1025141933): cada parámetro una vez y su '
        'calificación vale para todas; se envía una por item', () {
      String fila(String sec, String item, String ot) =>
          '{"secuencial":"$sec","item":"$item","ordentrabajo":"$ot",'
          '"sucursal":"001","par":"$sec - PARAMETRO $sec","tpar":"TEC"}';
      final data = '{"results":[${[
        for (final (item, ot) in [
          ('5915', 'OT0000172714'),
          ('760', 'OT0000172715'),
          ('2024', 'OT0000172716'),
        ])
          for (final sec in ['001', '002', '011']) fila(sec, item, ot),
      ].join(',')}]}';
      final ps = ControlCalidadMapper.parametrosCalificar(data);
      expect(ps, hasLength(9));

      final grupos = ControlCalidadMapper.porParametro(ps);
      expect(grupos.map((g) => g.first.parametro),
          ['001 - PARAMETRO 001', '002 - PARAMETRO 002', '011 - PARAMETRO 011']);
      expect(grupos.every((g) => g.length == 3), isTrue);

      // Lo que hace la pantalla al elegir en el combo de un parámetro.
      for (final g in grupos) {
        for (final p in g) {
          p.cal = g.first.secuencial == '001'
              ? ControlCalidadMapper.calMarcada
              : '001';
        }
      }
      expect(ControlCalidadMapper.listadoCalificar(ps),
          '001-5915,001-760,001-2024');
    });

    test('opción 3: dispositivo para el comando', () {
      final d = ControlCalidadMapper.dispositivo(_op3)!;
      expect(d.codigoVehiculo, '1000001');
      expect(d.trabajo, 'AM');
      expect(d.idMarca, '11');
      expect(d.idModelo, '368');
      expect(d.vid, '860001');
    });

    test('vacío y fila de error del RESTlet = sin datos', () {
      expect(ControlCalidadMapper.ordenes('{"results":[]}'), isEmpty);
      expect(
        ControlCalidadMapper.ordenes(
            '{"results":[{"idordenservicio":"","ordenservicio":""}]}'),
        isEmpty,
      );
      expect(ControlCalidadMapper.dispositivo('{}'), isNull);
    });

    test('GuardarCabecera: secuencial-item de los "002"', () {
      final c = ControlConsulta(
        ordenes: ControlCalidadMapper.ordenes(_op1),
        parametros: ControlCalidadMapper.parametrosCalificar(_op2),
        dispositivo: ControlCalidadMapper.dispositivo(_op3),
      );
      c.parametros[0].cal = '002';
      c.parametros[2].cal = '002';
      final dto = ControlCalidadMapper.cabecera(
        c: c,
        usuario: '1617',
        subsidiaria: '2',
      );
      expect(dto['orden'], '1025100001', reason: 'número de la OS, no el id');
      expect(dto['vehiculo'], '1000001');
      expect(dto['sucursal'], '001');
      expect(dto['listadovehiculo'], '');
      expect(dto['listadocalificar'], '001-13139,009-13139');
      expect(dto['subsidiaria'], '2');
    });

    test('foto del técnico: número de la OS, id, origen CDC y secuencial', () {
      final f = ControlCalidadMapper.foto(
        orden: '1025141940',
        ordenServicio: '3400001',
        usuario: '1617',
        subsidiaria: '2',
        secuencial: 3,
        base64: 'AAA',
      );
      expect(f['orden'], '1025141940');
      expect(f['ordenservicio'], '3400001');
      expect(f['origen'], 'CDC');
      expect(f['secuencial'], '3');
      expect(f['subsidiaria'], '2');
      expect(f.containsKey('comentario'), isFalse);
    });

    test('EjecutarComando: como Android, sin ejecutar', () {
      const cmd = ControlComando(
        vid: '4600000001',
        codigoProducto: 'CM',
        codigoTipoDispositivo: '120',
        codigoComando: '2',
        nombreComando: 'Bloquear encendido',
      );
      final dto = ControlCalidadMapper.ejecutarComando(
        cmd: cmd,
        orden: '3400001',
        usuario: '1617',
        subsidiaria: '2',
      );
      expect(dto['opcion'], '3');
      expect(dto['vid'], '4600000001');
      expect(dto['idproducto'], 'CM');
      expect(dto['idcomando'], '2');
      expect(dto['idtipo'], '120');
      expect(dto['datami'], '');
      expect(dto['orden'], '3400001');
      expect(dto['origen'], 'M');
      expect(dto['subsidiaria'], '2');
    });

    test('comandos: forma de la traza de Android', () {
      final l = ControlCalidadMapper.comandos(
          '{"results":[{"vid":"1","codigoProducto":"CM",'
          '"codigoTipoDispositivo":"120","codigoComando":"3",'
          '"nombreComando":"Desbloquear encendido","encendido":"false",'
          '"id":"Comandos2","rowOrder":"1"}]}');
      expect(l.single.nombreComando, 'Desbloquear encendido');
      expect(l.single.codigoComando, '3');
    });

    test('ConsultarDatosControl y ConsultarComando: datos de la consulta', () {
      final c = ControlConsulta(
        ordenes: ControlCalidadMapper.ordenes(_op1),
        parametros: const [],
        dispositivo: ControlCalidadMapper.dispositivo(_op3),
      );
      expect(
        ControlCalidadMapper.parametrosControl(
            opcion: '5', c: c, usuario: '1617', subsidiaria: '2'),
        {
          'usuario': '1617',
          'ordenServicio': '3400001',
          'vehiculo': '1000001',
          'empresa': '001',
          'opcion': '5',
          'subsidiaria': '2',
        },
      );
      final cmd = ControlCalidadMapper.parametrosComando(
          c: c, usuario: '1617', subsidiaria: '2');
      expect(cmd['vehiculo'], '1000001');
      expect(cmd['producto'], 'AM');
      expect(cmd['marca'], '11');
      expect(cmd['modelo'], '368');
      expect(cmd['orden'], '3400001');
      expect(cmd['origen'], 'M');
      expect(cmd['opcion'], '2');
    });

    test('respuesta cruda: {} y results vacío = sin datos', () {
      expect(ControlCalidadMapper.respuesta({}).conDatos, isFalse);
      expect(ControlCalidadMapper.respuesta('{}').conDatos, isFalse);
      expect(ControlCalidadMapper.respuesta('{"results":[]}').conDatos, isFalse);
      expect(ControlCalidadMapper.respuesta('{"respuesta":[]}').conDatos,
          isFalse);
      expect(ControlCalidadMapper.respuesta(null).conDatos, isFalse);
      expect(ControlCalidadMapper.respuesta('{"results":[{"a":"1"}]}').conDatos,
          isTrue);
    });

    // Forma real de ConsultarDatosControl (Desa, 24/11/2026), datos ficticios.
    test('ConsultarDatosControl 1: parámetros del vehículo y listado', () {
      final ps = ControlCalidadMapper.paramsVehiculo(
          '{"respuesta":[{"codigo":"001","descripcion":"001 - ARMADO Y '
          'TAPIZADO","calificacion":"000","tipoParametro":"VEH",'
          '"secuencial":"","imagen":"","origen":"","orden_servicio":"",'
          '"tecnicoid":""},{"codigo":"008","descripcion":"008 - ALFOMBRA DE '
          'PISO","calificacion":"000","tipoParametro":"VEH","secuencial":"",'
          '"imagen":"","origen":"","orden_servicio":"","tecnicoid":""}]}');
      expect(ps.map((p) => p.codigo), ['001', '008']);
      expect(ps.first.calificacion, '000');
      expect(ControlCalidadMapper.listadoVehiculo(ps), '');
      ps[1].calificacion = '002';
      expect(ControlCalidadMapper.listadoVehiculo(ps), '008');
    });

    test('ConsultarDatosControl 1, forma nueva: codigo null y secuencial', () {
      final ps = ControlCalidadMapper.paramsVehiculo(
          '{"respuesta":[{"codigo":null,"descripcion":"001 - ARMADO Y '
          'TAPIZADO","calificacion":"000","tipoParametro":"VEH",'
          '"secuencial":"001","imagen":"","origen":"","orden_servicio":"",'
          '"tecnicoid":""},{"codigo":null,"descripcion":"008 - ALFOMBRA DE '
          'PISO","calificacion":"000","tipoParametro":"VEH",'
          '"secuencial":"008","imagen":"","origen":"","orden_servicio":"",'
          '"tecnicoid":""}]}');
      expect(ps, hasLength(2));
      expect(ps.first.codigo, '001');
      expect(ps.first.descripcion, '001 - ARMADO Y TAPIZADO');
      ps[1].calificacion = '002';
      expect(ControlCalidadMapper.listadoVehiculo(ps), '008');
    });

    test('ConsultarDatosControl 2: solo BUENO y MALO, nunca el 000', () {
      final cs = ControlCalidadMapper.calificaciones(
          '{"respuesta":[{"codigo":"000","descripcion":""},'
          '{"codigo":"001","descripcion":"BUENO"},'
          '{"codigo":"002","descripcion":"MALO"},'
          '{"codigo":"003","descripcion":""}]}');
      expect(cs.map((c) => c.codigo), ['001', '002']);
      expect(cs.map((c) => c.etiqueta), ['BUENO', 'MALO']);
    });

    test('ConsultarDatosControl 5: fotos del técnico', () {
      final fs = ControlCalidadMapper.fotos(
          '{"respuesta":[{"codigo":"1","descripcion":null,"imagen":"QUJD",'
          '"origen":"CDC","orden_servicio":"3400001","tecnicoid":"1617"}]}');
      expect(fs.single.imagen, 'QUJD');
      expect(fs.single.origen, 'CDC');
      expect(fs.single.ordenServicio, '3400001');
    });

    test('EjecutarComando: se muestra result; isSuccess false es error', () {
      expect(
        ControlCalidadMapper.resultadoComando(
            '{"statusCode":200,"isSuccess":true,"messages":"Grabado con exito",'
            '"index":"0","pages":"0","result":"1Comando enviado con éxito a la '
            'unidad.Unidad Bloqueada."}'),
        '1Comando enviado con éxito a la unidad.Unidad Bloqueada.',
      );
      expect(
        () => ControlCalidadMapper.resultadoComando(
            '{"statusCode":400,"isSuccess":false,"messages":["Error, VID '
            'inválido"],"result":null}'),
        throwsA(isA<ApiException>()
            .having((e) => e.message, 'message', 'Error, VID inválido')),
      );
      expect(ControlCalidadMapper.resultadoComando('texto plano'), 'texto plano');
    });

    test('datoVehiculo: marca, modelo y chasis del resumen de la opción 3', () {
      const v = 'PLC.:ABC-1234 MOT.:MOT123 CHA.:CHA0000001 MAR.:DFSK '
          'TIP.:JEEP MOD.:GLORY 560 AC 1.8 5P 4X2 TM COL.:AZUL';
      expect(ControlCalidadMapper.datoVehiculo(v, 'MAR'), 'DFSK');
      expect(ControlCalidadMapper.datoVehiculo(v, 'MOD'),
          'GLORY 560 AC 1.8 5P 4X2 TM');
      expect(ControlCalidadMapper.datoVehiculo(v, 'CHA'), 'CHA0000001');
      expect(ControlCalidadMapper.datoVehiculo('', 'MAR'), '');
    });

    test('ConsultarComando: claves en mayúsculas', () {
      final l = ControlCalidadMapper.comandos(
          '{"results":[{"INDICE":"0","MENSAJE":"","VID":"8600001",'
          '"CODIGOPRODUCTO":"AM","CODIGOTIPODISPOSITIVO":"322",'
          '"CODIGOCOMANDO":"2","NOMBRECOMANDO":"BLOQUEAR ENCENDIDO",'
          '"ID":"COMANDOS1","ROWORDER":"0"}]}');
      expect(l.single.nombreComando, 'BLOQUEAR ENCENDIDO');
      expect(l.single.codigoTipoDispositivo, '322');
      expect(l.single.vid, '8600001');
    });
  });
}
