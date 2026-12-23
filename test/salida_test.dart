import 'package:flutter_test/flutter_test.dart';
import 'package:app_taller_lt/models/workshop_models.dart';
import 'package:app_taller_lt/repositories/documento_pdf.dart';
import 'package:app_taller_lt/repositories/salida_mapper.dart';

/// Spec 009 · Salida de Vehículos. Forma real de ConsultaRecepcionGeneral
/// (Desa, 23/11/2026) con datos ficticios.
const _lista =
    '{"results":[{"RECE":"1300001","ORDE":"3400001","ORDENET":"1025100001",'
    '"ENTR":"CLIENTE UNO","RECI":"CLIENTE UNO","VEH":"600001",'
    '"CLI":"0900000001","CLIE":"","VEHI":"","TURID":"46",'
    '"TALL":"GUAYAQUIL VERNAZA (AFUERA)","CATE":"","TRAB":"",'
    '"TIPO":"RECEPCION","CODTP":"1"},'
    '{"RECE":"1300002","ORDE":"3400002","ORDENET":"1025100002",'
    '"ENTR":"CLIENTE DOS","RECI":"CLIENTE DOS","VEH":"600002",'
    '"CLI":"0900000002","CLIE":"0900000002 - JUAN PRUEBA","VEHI":"",'
    '"TURID":"46","TALL":"GUAYAQUIL VERNAZA (AFUERA)","CATE":"","TRAB":"",'
    '"TIPO":"REVISION TECNICA","CODTP":"2"}]}';

const _conteos =
    '{"results":[{"CANT":"0","TIP":"Salida","ORI":"1"},'
    '{"CANT":"1","TIP":"Aprobacion","ORI":"2"},'
    '{"CANT":"3","TIP":"Control","ORI":"3"},'
    '{"CANT":"2","TIP":"Revision","ORI":"4"},'
    '{"CANT":"4","TIP":"Recepcion","ORI":"5"},'
    '{"CANT":"10","TIP":"Total","ORI":"6"}]}';

void main() {
  group('SalidaMapper', () {
    test('lista: OS, cédula, cliente, vehículo y etapa', () {
      final rows = SalidaMapper.lista(_lista);
      expect(rows, hasLength(2));
      final a = rows[0];
      expect(a.order.os, 'OS1025100001');
      expect(a.order.idOrdenServicio, '3400001');
      expect(a.order.idVehiculo, '600001');
      expect(a.order.client.ruc, '0900000001');
      expect(a.order.client.name, '');
      expect(a.taller, 'GUAYAQUIL VERNAZA (AFUERA)');
      expect(a.entregaCliente, 'CLIENTE UNO');
      expect(a.stage, OrderStage.recepcion);
      final b = rows[1];
      expect(b.order.client.name, 'JUAN PRUEBA');
      expect(b.stage, OrderStage.revision);
      expect(b.tipo, 'REVISION TECNICA');
    });

    test('etapa por texto (no por código)', () {
      expect(SalidaMapper.etapa('CONTROL CALIDAD'), OrderStage.control);
      expect(SalidaMapper.etapa('Control'), OrderStage.control);
      expect(SalidaMapper.etapa('Aprobacion'), OrderStage.aprobacion);
      expect(SalidaMapper.etapa('SALIDA'), OrderStage.salida);
      expect(SalidaMapper.etapa('Revision'), OrderStage.revision);
      expect(SalidaMapper.etapa('RECEPCION'), OrderStage.recepcion);
      expect(SalidaMapper.etapa('???'), OrderStage.recepcion);
    });

    test('conteos de la opción 9 y Total aparte', () {
      final c = SalidaMapper.conteos(_conteos);
      expect(c.total, 10);
      expect(c.porEtapa[OrderStage.recepcion], 4);
      expect(c.porEtapa[OrderStage.revision], 2);
      expect(c.porEtapa[OrderStage.control], 3);
      expect(c.porEtapa[OrderStage.aprobacion], 1);
      expect(c.porEtapa[OrderStage.salida], 0);
    });

    test('parámetros de la consulta llevan subsidiaria', () {
      final p = SalidaMapper.parametros(
        opcion: SalidaMapper.opcionLista,
        usuario: '1617',
        subsidiaria: '2',
        desde: DateTime(2026, 11, 1),
        hasta: DateTime(2026, 11, 23),
      );
      expect(p, {
        'opcion': '8',
        'fechaini': '01/11/2026',
        'fechafin': '23/11/2026',
        'usuario': '1617',
        'subsidiaria': '2',
      });
    });

    test('GenerarEntregaVehiculo: orden sin "OS", envio N y firma vacía', () {
      final r = SalidaMapper.lista(_lista)[1];
      expect(SalidaMapper.generar(r, usuario: '1617', subsidiaria: '2'), {
        'cliente': '0900000002',
        'usuario': '1617',
        'orden': '1025100002',
        'vehiculo': '600002',
        'firma': '',
        'envio': 'N',
        'subsidiaria': '2',
      });
    });

    test('GenerarDocumentoPdf REVEH: OS con "OS", ORDE y la firma', () {
      final r = SalidaMapper.lista(_lista)[1];
      expect(
        DocumentoPdf.deOrden(r.order,
            tipo: DocumentoPdf.entrega,
            usuario: '1617',
            subsidiaria: '2',
            firma: 'iVBORw0KGgo='),
        {
          'usuario': '1617',
          'cliente': '0900000002',
          'orden': 'OS1025100002',
          'vehiculo': '600002',
          'sucursal': '0',
          'firma': 'iVBORw0KGgo=',
          'ordenNetsuite': '3400002',
          'vehiculoNetsuite': '600002',
          'subsidiaria': '2',
          'tipo': 'REVEH',
        },
      );
    });

    test('respuesta inesperada = sin filas ni conteos', () {
      expect(SalidaMapper.lista('{}'), isEmpty);
      expect(SalidaMapper.conteos('x').total, 0);
    });
  });
}
