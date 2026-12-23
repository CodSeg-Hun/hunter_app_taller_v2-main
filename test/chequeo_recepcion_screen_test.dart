import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_taller_lt/core/app_config.dart';
import 'package:app_taller_lt/models/session_models.dart';
import 'package:app_taller_lt/models/subsidiaria.dart';
import 'package:app_taller_lt/models/workshop_models.dart';
import 'package:app_taller_lt/repositories/api_client.dart';
import 'package:app_taller_lt/repositories/app_repositories.dart';
import 'package:app_taller_lt/repositories/mock_taller_repository.dart';
import 'package:app_taller_lt/screens/chequeo/chequeo_recepcion_screen.dart';
import 'package:app_taller_lt/state/asignacion_state.dart';
import 'package:app_taller_lt/widgets/acta_pdf.dart';

/// Auditoría del 11/11/2026: recepción del técnico (Limpiar durante el
/// envío, Grabar/Continuar) y búsquedas de Asignación que se pisan.

class _Repo extends MockTallerRepository {
  final envios = <Map<String, String>>[];
  Completer<String>? pendiente;

  @override
  Future<String> guardarRecepcionTecnico(Map<String, String> dto) {
    envios.add(dto);
    return (pendiente = Completer<String>()).future;
  }
}

/// Asignación con respuestas que el test suelta en el orden que quiere.
class _RepoLento extends MockTallerRepository {
  final pedidos = <Completer<List<WorkOrder>>>[];

  @override
  Future<List<WorkOrder>> fetchAsignacion({
    String os = '',
    String taller = '',
    bool soloRecepcionada = false,
    DateTime? desde,
    DateTime? hasta,
  }) {
    final c = Completer<List<WorkOrder>>();
    pedidos.add(c);
    return c.future;
  }
}

WorkOrder _ot(String ot) => WorkOrder(
      ot: ot,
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

ButtonStyleButton _boton(WidgetTester t, String texto) =>
    t.widget<ButtonStyleButton>(find.ancestor(
      of: find.text(texto),
      matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
    ));

void main() {
  late _Repo repo;

  setUp(() {
    // Estas pruebas recorren las ventanas técnicas (JSON y respuesta).
    AppConfig.modoDebug = true;
    repo = _Repo();
    Repositories.taller = repo;
    Repositories.session = UserSession(
      token: 't',
      usuario: 'pnavar',
      nombre: 'SUPERVISOR',
      rol: 'S',
      pantallas: RolePermissions.pantallasDe('S')!,
      subsidiaria: Subsidiaria.ecuador,
      usuarioId: '1617',
      usuarioNet: '2650',
    );
  });

  tearDown(() {
    AppConfig.modoDebug = false;
    Repositories.taller = const MockTallerRepository();
    Repositories.session = null;
  });

  testWidgets(
      'durante el envío no se puede Limpiar; tras grabar, tocar el campo no '
      'vuelve a "Grabar"', (t) async {
    t.view.physicalSize = const Size(1200, 2000);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
        MaterialApp(home: ChequeoRecepcionScreen(workOrder: _ot('OT1'))));
    await t.pumpAndSettle();

    await t.tap(find.byWidgetPredicate(
        (w) => w is Radio<bool> && w.value == false)); // Sin Novedades
    await t.enterText(find.widgetWithText(TextField, 'Recepción'), 'Todo ok');
    await t.tap(find.text('Grabar'));
    await t.pumpAndSettle();
    await t.tap(find.descendant(
        of: find.byType(Dialog), matching: find.text('Enviar')));
    await t.pump();

    // Enviando: Limpiar deshabilitado (antes borraba Con/Sin novedad y
    // "Continuar al chequeo" fallaba).
    expect(find.text('Enviando…'), findsOneWidget);
    expect(_boton(t, 'Limpiar').onPressed, isNull);

    repo.pendiente!.complete('OK');
    await t.pumpAndSettle();
    await t.tap(find.text('Cerrar'));
    await t.pumpAndSettle();
    expect(find.text('Continuar al chequeo'), findsOneWidget);

    // Tocar el campo (mover el cursor) no cambia el texto: sigue en
    // "Continuar al chequeo" y no reenvía.
    await t.tap(find.widgetWithText(TextField, 'Recepción'));
    await t.pumpAndSettle();
    expect(find.text('Continuar al chequeo'), findsOneWidget);
    expect(find.text('Grabar'), findsNothing);

    // Editar el texto de verdad sí vuelve a "Grabar".
    await t.enterText(
        find.widgetWithText(TextField, 'Recepción'), 'Todo ok, rayón');
    await t.pumpAndSettle();
    expect(find.text('Grabar'), findsOneWidget);
    expect(repo.envios, hasLength(1));
  });

  group('Versión del usuario final (sin ventanas técnicas)', () {
    setUp(() => AppConfig.modoDebug = false);

    Future<void> grabar(WidgetTester t) async {
      t.view.physicalSize = const Size(1200, 2000);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      await t.pumpWidget(
          MaterialApp(home: ChequeoRecepcionScreen(workOrder: _ot('OT1'))));
      await t.pumpAndSettle();
      await t.tap(find.byWidgetPredicate(
          (w) => w is Radio<bool> && w.value == false)); // Sin Novedades
      await t.enterText(
          find.widgetWithText(TextField, 'Recepción'), 'Todo ok');
      await t.tap(find.text('Grabar'));
      await t.pump();
    }

    testWidgets('Grabar envía directo y ofrece Continuar al chequeo',
        (t) async {
      await grabar(t);
      expect(find.text('JSON a enviar'), findsNothing);
      expect(repo.envios, hasLength(1));

      repo.pendiente!.complete('{"CODIGO":"1"}');
      await t.pumpAndSettle();
      expect(find.text('Guardado'), findsOneWidget);
      expect(find.text('Respuesta del servidor'), findsNothing);
      expect(find.textContaining('CODIGO'), findsNothing);
      expect(
          find.descendant(
              of: find.byType(Dialog),
              matching: find.text('Continuar al chequeo')),
          findsOneWidget);
    });

    testWidgets('error: mensaje simple, sin código HTTP ni cuerpo', (t) async {
      await grabar(t);
      repo.pendiente!.completeError(const ApiException(
          'Error del servidor (500).',
          statusCode: 500));
      await t.pumpAndSettle();
      expect(find.text('No se guardó'), findsOneWidget);
      expect(find.textContaining('Error del servidor (500).'), findsOneWidget);
      expect(find.textContaining('HTTP 500'), findsNothing);
      expect(find.textContaining('Cuerpo'), findsNothing);
    });
  });

  testWidgets('con el dedo sobre el acta la lista no se desplaza (PDF)',
      (t) async {
    t.view.physicalSize = const Size(1280, 800); // tablet horizontal
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
        MaterialApp(home: ChequeoRecepcionScreen(workOrder: _ot('OT1'))));
    await t.pumpAndSettle();

    ScrollPhysics? fisica() => t.widget<ListView>(find.byType(ListView)).physics;
    expect(fisica(), isNot(isA<NeverScrollableScrollPhysics>()),
        reason: 'fuera del acta la lista se mueve');

    final dedo = await t.startGesture(t.getCenter(find.byType(ActaPdf)));
    await t.pump();
    expect(fisica(), isA<NeverScrollableScrollPhysics>(),
        reason: 'el arrastre es del PDF');

    await dedo.up();
    await t.pump();
    expect(fisica(), isNot(isA<NeverScrollableScrollPhysics>()));
  });

  test('Asignación: gana la última búsqueda pedida, no la última en llegar',
      () async {
    final lento = _RepoLento();
    Repositories.taller = lento;
    final s = AsignacionState();
    final primera = s.buscar(os: '1');
    final segunda = s.buscar(os: '2');
    lento.pedidos[1].complete([_ot('NUEVA')]);
    await segunda;
    lento.pedidos[0].complete([_ot('VIEJA')]); // llega tarde
    await primera;
    expect(s.resultados.map((w) => w.ot), ['NUEVA']);
    s.dispose();
  });
}
