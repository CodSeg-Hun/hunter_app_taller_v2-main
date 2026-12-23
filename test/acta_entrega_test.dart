import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_taller_lt/models/workshop_models.dart';
import 'package:app_taller_lt/repositories/app_repositories.dart';
import 'package:app_taller_lt/repositories/mock_taller_repository.dart';
import 'package:app_taller_lt/repositories/recepcion_mapper.dart';
import 'package:app_taller_lt/screens/salida/acta_entrega_screen.dart';
import 'package:app_taller_lt/widgets/firma_pad.dart';

/// Firma del cliente (opcional) en el acta de entrega de Salida y en la
/// Recepción, exportada como PNG en base64.

final _fila = SalidaRow(
  order: RecepcionMapper.orden({
    'ordenservicio': 'OS1025141933',
    'idVehiculo': '1046750',
  }),
  taller: '',
  entregaCliente: '',
  stage: OrderStage.control,
);

/// Abre [pantalla] (o la ventana de firma) desde un botón para poder leer
/// lo que devuelve.
Future<List<String?>> _abrir(
  WidgetTester t,
  Future<String?> Function(BuildContext) abrir,
) async {
  t.view.physicalSize = const Size(1200, 1600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  final devuelto = <String?>[];
  await t.pumpWidget(
    MaterialApp(
      home: Builder(
        builder: (ctx) => TextButton(
          onPressed: () async => devuelto.add(await abrir(ctx)),
          child: const Text('abrir'),
        ),
      ),
    ),
  );
  await t.tap(find.text('abrir'));
  await t.pumpAndSettle();
  return devuelto;
}

Future<String?> _acta(BuildContext ctx) => Navigator.push<String>(
  ctx,
  MaterialPageRoute(builder: (_) => ActaEntregaScreen(row: _fila)),
);

/// Toca [boton] dejando correr la exportación real de la imagen.
Future<void> _tocarYExportar(WidgetTester t, String boton) async {
  await t.runAsync(() async {
    await t.tap(find.text(boton));
    await Future<void>.delayed(const Duration(milliseconds: 300));
  });
  await t.pumpAndSettle();
}

void _esPng(String? base64) =>
    expect(base64Decode(base64!).sublist(1, 4), utf8.encode('PNG'));

void main() {
  setUp(() => Repositories.taller = const MockTallerRepository());

  group('Salida › Acta de Entrega', () {
    testWidgets('sin firma sigue con la firma vacía (opcional)', (t) async {
      final devuelto = await _abrir(t, _acta);
      expect(find.text('Acta de Entrega · OS1025141933'), findsOneWidget);
      expect(find.text('Firma del cliente (opcional)'), findsOneWidget);
      await t.tap(find.text('Enviar acta'));
      await t.pumpAndSettle();
      expect(devuelto, ['']);
    });

    testWidgets('con firma devuelve un PNG en base64', (t) async {
      final devuelto = await _abrir(t, _acta);
      await t.drag(find.byType(FirmaPad), const Offset(150, 30));
      await t.pump();
      await _tocarYExportar(t, 'Enviar acta');
      _esPng(devuelto.single);
    });

    testWidgets('Limpiar borra la firma', (t) async {
      final devuelto = await _abrir(t, _acta);
      await t.drag(find.byType(FirmaPad), const Offset(150, 30));
      await t.pump();
      await t.tap(find.text('Limpiar'));
      await t.pump();
      await t.tap(find.text('Enviar acta'));
      await t.pumpAndSettle();
      expect(devuelto, ['']);
    });
  });

  group('Recepción › ventana de firma', () {
    testWidgets('Aceptar con firma devuelve un PNG en base64', (t) async {
      final devuelto = await _abrir(t, pedirFirma);
      expect(find.text('Firma del cliente'), findsOneWidget);
      await t.drag(find.byType(FirmaPad), const Offset(150, 30));
      await t.pump();
      await _tocarYExportar(t, 'Aceptar');
      _esPng(devuelto.single);
    });

    testWidgets('Cancelar no cambia nada', (t) async {
      final devuelto = await _abrir(t, pedirFirma);
      await t.tap(find.text('Cancelar'));
      await t.pumpAndSettle();
      expect(devuelto, [null]);
    });
  });
}
