import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_taller_lt/core/app_config.dart';
import 'package:app_taller_lt/core/ubicacion.dart';
import 'package:app_taller_lt/models/chequeo_detalle.dart';
import 'package:app_taller_lt/models/session_models.dart';
import 'package:app_taller_lt/models/subsidiaria.dart';
import 'package:app_taller_lt/models/workshop_models.dart';
import 'package:app_taller_lt/repositories/app_repositories.dart';
import 'package:app_taller_lt/repositories/mock_taller_repository.dart';
import 'package:app_taller_lt/repositories/taller_repository.dart';
import 'package:app_taller_lt/screens/chequeo/chequeo_form_screen.dart';

/// Pantalla del formulario de Chequeo con el usuario tocando botones
/// (revisión senior, 09/11/2026): Motivo → GrabaIncidencia y el botón que
/// siempre se libera. Sin GPS, la ubicación queda como aviso y se envía
/// igual.

class _Repo extends MockTallerRepository {
  final incidencias = <Map<String, String>>[];

  /// Si no es null, GrabaIncidencia espera a que se complete.
  Completer<void>? bloqueo;

  @override
  Future<String> grabarIncidencia(Map<String, String> query) async {
    await bloqueo?.future;
    incidencias.add(query);
    return 'OK';
  }

  final chequeos = <Map<String, String>>[];
  final auditorias = <EventoOrden>[];

  @override
  Future<void> actualizarOrden(
    EventoOrden evento, {
    required String ordenId,
    required String orden,
  }) async =>
      auditorias.add(evento);

  @override
  Future<String> guardarChequeo(Map<String, String> dto) async {
    chequeos.add(dto);
    return 'OK';
  }
}

late _Repo _repo;

final _w = WorkOrder(
  ot: 'OT0000100001',
  os: 'OS1099000001',
  tipoTrabajo: '001 - INST. DISPOSITIVO',
  productos: 'PRODUCTO',
  concesionario: '',
  cliente: 'CLIENTE PRUEBA',
  vehiculo: 'PLC.:ABC-1234 MOT.:MOT123 CHA.:CHA123',
  idOrdenServicio: '200001',
);

Future<void> _abrirMotivo(WidgetTester t) async {
  // Pantalla como la de Chrome: con 800×600 la pestaña Motivo queda afuera.
  t.view.physicalSize = const Size(1400, 1600);
  t.view.devicePixelRatio = 1;
  addTearDown(t.view.reset);
  await t.pumpWidget(MaterialApp(
    home: ChequeoFormScreen(
      workOrder: _w,
      conNovedad: false,
      // Sin GPS (como sin permiso): debe quedar como aviso, no trabar.
      leerUbicacion: () async =>
          throw const UbicacionException('Sin permiso de ubicación'),
    ),
  ));
  await t.pumpAndSettle();
  await t.tap(find.text('Motivo').first);
  await t.pumpAndSettle();
  // Elige "Accesorio" en el combo de Motivo.
  await t.tap(find.byType(DropdownButtonFormField<String>).first);
  await t.pumpAndSettle();
  await t.tap(find.text('Accesorio').last);
  await t.pumpAndSettle();
}

/// Botón Enviar de la pestaña Motivo (no el de la ventana del JSON).
Finder get _enviarMotivo => find.widgetWithText(ElevatedButton, 'Enviar');

void main() {
  setUp(() {
    // Estas pruebas recorren las ventanas técnicas (JSON y respuesta).
    AppConfig.modoDebug = true;
    _repo = _Repo();
    Repositories.taller = _repo;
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

  testWidgets('Motivo sin comentario: avisa y no envía', (t) async {
    await _abrirMotivo(t);
    await t.tap(_enviarMotivo);
    await t.pumpAndSettle();
    expect(find.text('Escribe el comentario del motivo.'), findsOneWidget);
    expect(find.text('JSON a enviar'), findsNothing);
    expect(_repo.incidencias, isEmpty);
  });

  testWidgets(
      'Motivo con comentario: id2 = comentario, UsuarioNet y el botón se '
      'libera aunque no haya GPS', (t) async {
    await _abrirMotivo(t);
    await t.enterText(find.widgetWithText(TextField, 'Comentario'), 'Rayón');
    await t.tap(_enviarMotivo);
    await t.pumpAndSettle();

    expect(find.text('JSON a enviar'), findsOneWidget);
    expect(_repo.incidencias, isEmpty, reason: 'no envía sin confirmar');
    await t.tap(find.descendant(
        of: find.byType(Dialog), matching: find.text('Enviar')));
    await t.pumpAndSettle();
    await t.tap(find.text('Cerrar'));
    await t.pumpAndSettle();

    final q = _repo.incidencias.single;
    expect(q['id1'], '1'); // código de "Accesorio" en el demo
    expect(q['id2'], 'Rayón');
    expect(q['usuario'], '2650');
    expect(q['subsidiaria'], '2');
    expect(find.text('Motivo "Accesorio" guardado.'), findsOneWidget);
    // El botón volvió a estar disponible (no quedó en "Enviando…").
    expect(t.widget<ElevatedButton>(_enviarMotivo).onPressed, isNotNull);
  });

  testWidgets('Motivo: aviso "Grabando motivo…" mientras se envía', (t) async {
    await _abrirMotivo(t);
    await t.enterText(find.widgetWithText(TextField, 'Comentario'), 'Rayón');
    await t.tap(_enviarMotivo);
    await t.pumpAndSettle();
    expect(find.text('Grabando motivo…'), findsNothing,
        reason: 'no durante la vista previa');

    _repo.bloqueo = Completer<void>();
    await t.tap(find.descendant(
        of: find.byType(Dialog), matching: find.text('Enviar')));
    await t.pump();
    await t.pump();
    expect(find.text('Grabando motivo…'), findsOneWidget);

    _repo.bloqueo!.complete();
    await t.pumpAndSettle();
    expect(find.text('Grabando motivo…'), findsNothing);
    await t.tap(find.text('Cerrar'));
    await t.pumpAndSettle();
    expect(_repo.incidencias, hasLength(1));
    expect(_repo.auditorias, [EventoOrden.chequeo], reason: 'Motivo sí');
  });

  testWidgets(
      'Dispositivo: se elige la Orden ("Seleccione") y su dispositivo solo '
      'se muestra; Ubicación solo números y el switch pide la Ubicación y '
      'asigna sin ventana de confirmación',
      (t) async {
    t.view.physicalSize = const Size(1400, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    Repositories.taller = _RepoTipo('002', 'MON');
    await t.pumpWidget(MaterialApp(
      home: ChequeoFormScreen(workOrder: _w, conNovedad: false),
    ));
    await t.pumpAndSettle();
    await t.tap(find.text('Dispositivo').first);
    await t.pumpAndSettle();

    expect(find.text('Seleccione'), findsOneWidget, reason: 'solo Orden');
    expect(find.text('Ubicación'), findsNothing, reason: 'sin orden');
    await _elegir(t, 'Orden', _w.ot);
    expect(find.text('MON - 4634238459'), findsOneWidget,
        reason: 'el dispositivo de la OT, solo informativo');
    expect(find.byType(DropdownButtonFormField<String?>), findsOneWidget);

    final ubicacion = _campo('Ubicación');
    expect(t.widget<TextField>(ubicacion).controller!.text, '100',
        reason: 'viene con la del servidor');
    await t.enterText(ubicacion, 'A1b2');
    expect(t.widget<TextField>(ubicacion).controller!.text, '12');

    await t.enterText(ubicacion, '');
    await t.tap(find.byType(Switch));
    await t.pumpAndSettle();
    expect(find.text('Debe ingresar la ubicación.'), findsOneWidget);
    expect(t.widget<Switch>(find.byType(Switch)).value, isFalse);

    await t.enterText(_campo('Ubicación'), '5');
    await t.tap(find.byType(Switch));
    await t.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing, reason: 'asigna directo');
    expect(t.widget<Switch>(find.byType(Switch)).value, isTrue);
    expect(t.widget<TextField>(_campo('Ubicación')).enabled, isFalse,
        reason: 'bloqueada al asignar, como Android');
  });

  /// O/T de la OS1099000001; [tecnico] vacío = sin asignar.
  WorkOrder otOs(String n, {String tecnico = ''}) => WorkOrder(
        ot: 'OT000010000$n',
        os: 'OS1099000001',
        tipoTrabajo: '001 - INST. DISPOSITIVO',
        productos: 'PRODUCTO $n',
        concesionario: '',
        cliente: 'CLIENTE PRUEBA',
        vehiculo: 'PLC.:ABC-1234 MOT.:MOT123 CHA.:CHA123',
        idOrdenServicio: '200001',
        idOrdenTrabajo: '10000$n',
        tecnico: tecnico.isEmpty
            ? Technician.sinAsignar
            : Technician(code: tecnico, name: 'TECNICO $tecnico'),
      );

  /// Abre el chequeo de [ots] (alta para que las 3 O/T de Ordenes quepan),
  /// confirma Vehículo y Cliente y pulsa Finalizar.
  Future<void> finalizarOs(
    WidgetTester t,
    List<WorkOrder> ots, {
    Future<List<WorkOrder>> Function()? recargarOts,
    void Function()? enOrdenes,
  }) async {
    t.view.physicalSize = const Size(1400, 3200);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(MaterialApp(
      home: Builder(
        builder: (ctx) => TextButton(
          onPressed: () => Navigator.push(
            ctx,
            MaterialPageRoute(
              builder: (_) => ChequeoFormScreen(
                workOrder: ots[1],
                conNovedad: false,
                ordenes: ots,
                leerUbicacion: () async => (latitud: '-2.1', longitud: '-79.8'),
                recargarOts: recargarOts,
              ),
            ),
          ),
          child: const Text('abrir'),
        ),
      ),
    ));
    await t.tap(find.text('abrir'));
    await t.pumpAndSettle();
    expect(find.text('Chequeo · OS1099000001'), findsOneWidget);

    for (final tab in ['Vehículo', 'Cliente']) {
      await t.tap(find.text(tab).first);
      await t.pumpAndSettle();
      await t.tap(find.byType(Switch).first);
      await t.pumpAndSettle();
    }
    await t.tap(find.text('Ordenes').first);
    await t.pumpAndSettle();
    enOrdenes?.call();

    await t.tap(find.text('Finalizar chequeo'));
    await t.pumpAndSettle();
  }

  testWidgets(
      'chequeo por OS: título con la OS, Ordenes con las 3 O/T una debajo '
      'de otra (sin elegir) y Finalizar graba las 3', (t) async {
    final ots = [
      for (final n in ['1', '2', '3']) otOs(n, tecnico: '2402'),
    ];
    await finalizarOs(t, ots, enOrdenes: () {
      for (final o in ots) {
        expect(find.text(o.ot), findsWidgets);
        expect(find.text('PRODUCTO ${o.ot.substring(11)}'), findsOneWidget);
      }
      expect(find.byType(Divider), findsNWidgets(2), reason: 'línea entre O/T');
      expect(find.byType(Switch), findsNothing, reason: 'sin Datos Correctos');
    });
    await t.tap(find.descendant(
        of: find.byType(Dialog), matching: find.text('Enviar')));
    await t.pumpAndSettle();
    await t.tap(find.text('Cerrar'));
    await t.pumpAndSettle();
    expect(_repo.chequeos.map((d) => d['ordentrabajo']),
        ['OT0000100001', 'OT0000100002', 'OT0000100003']);
    expect(_repo.auditorias, isEmpty,
        reason: 'Finalizar no envía ActualizarOrden');
    expect(find.text('abrir'), findsOneWidget, reason: 'volvió a la lista');
  });

  testWidgets(
      'Finalizar toma el técnico actual: reasignado con el chequeo abierto',
      (t) async {
    // En la lista estaban sin técnico; al grabar la consulta ya trae al 2402.
    final ots = [for (final n in ['1', '2', '3']) otOs(n)];
    var consultas = 0;
    await finalizarOs(t, ots, recargarOts: () async {
      consultas++;
      return [for (final n in ['1', '2', '3']) otOs(n, tecnico: '2402')];
    });
    expect(consultas, 1);
    await t.tap(find.descendant(
        of: find.byType(Dialog), matching: find.text('Enviar')));
    await t.pumpAndSettle();
    await t.tap(find.text('Cerrar'));
    await t.pumpAndSettle();
    expect(_repo.chequeos.map((d) => d['idtecnico']), ['2402', '2402', '2402']);
  });

  testWidgets(
      'Finalizar con una O/T que sigue sin técnico: avisa y no graba nada',
      (t) async {
    final ots = [for (final n in ['1', '2', '3']) otOs(n, tecnico: '2402')];
    await finalizarOs(t, ots, recargarOts: () async => [
          otOs('1', tecnico: '2402'),
          otOs('2'), // SIN ASIGNAR en el servidor
          otOs('3', tecnico: '2402'),
        ]);
    expect(find.text('Sin técnico asignado'), findsOneWidget);
    expect(
        find.descendant(
            of: find.byType(AlertDialog),
            matching: find.textContaining('OT0000100002')),
        findsOneWidget);
    expect(find.text('JSON a enviar'), findsNothing);
    await t.tap(find.text('Aceptar'));
    await t.pumpAndSettle();
    expect(_repo.chequeos, isEmpty, reason: 'no se llamó a Grabatrabajos');
    expect(find.text('Chequeo · OS1099000001'), findsOneWidget,
        reason: 'sigue en el chequeo');
  });

  for (final (tipo, prefijo, campos) in [
    ('001', 'LOJ', ['Activación', 'Number Box', 'Ubicación']),
    ('002', 'MON', [
      'Serie', 'Unidad', 'Modelo', 'Vid', 'Ip', 'Sim Card', 'Ubicación', //
      'Servidor', 'Firmware', 'Script', 'APN',
    ]),
  ]) {
    testWidgets('Dispositivo tipo $tipo: sus campos y sin Respuesta',
        (t) async {
      t.view.physicalSize = const Size(1400, 1600);
      t.view.devicePixelRatio = 1;
      addTearDown(t.view.reset);
      Repositories.taller = _RepoTipo(tipo, prefijo);
      await t.pumpWidget(MaterialApp(
        home: ChequeoFormScreen(workOrder: _w, conNovedad: false),
      ));
      await t.pumpAndSettle();
      await t.tap(find.text('Dispositivo').first);
      await t.pumpAndSettle();
      await _elegir(t, 'Orden', _w.ot);
      for (final c in campos) {
        expect(find.text(c), findsOneWidget, reason: c);
      }
      expect(find.text('Respuesta'), findsNothing);
      expect(find.text('RESP'), findsNothing);
      if (tipo == '001') expect(find.text('Sim Card'), findsNothing);
    });
  }
}

/// Elige [opcion] en el combo con "Seleccione" de la etiqueta [label].
Future<void> _elegir(WidgetTester t, String label, String opcion) async {
  // La clave del combo empieza con su etiqueta ("Dispositivo·…").
  await t.tap(find.byWidgetPredicate((w) =>
      w is DropdownButtonFormField<String?> &&
      w.key is ValueKey<String> &&
      (w.key! as ValueKey<String>).value.startsWith('$label·')));
  await t.pumpAndSettle();
  await t.tap(find.text(opcion).last);
  await t.pumpAndSettle();
}

/// Campo de texto de la fila con la etiqueta [label].
Finder _campo(String label) => find.descendant(
      of: find.ancestor(of: find.text(label), matching: find.byType(Row))
          .first,
      matching: find.byType(TextField),
    );

/// Dispositivo del tipo pedido (con prefijo LOJ/MON en el combo), con
/// Respuesta en los datos: la pantalla no debe mostrarla.
class _RepoTipo extends MockTallerRepository {
  _RepoTipo(this.tipo, this.prefijo);

  final String tipo;
  final String prefijo;

  @override
  Future<DetalleChequeo> fetchDetalleChequeo(WorkOrder w) async {
    final d = await super.fetchDetalleChequeo(w);
    return DetalleChequeo(
      orden: d.orden,
      // La O/T tiene este dispositivo (relación de la opción 2).
      trabajos: [TrabajoOrden(ot: w.ot, dispositivo: '4634238459')],
      dispositivos: [
        ItemCombo(codigo: '4634238459', descripcion: '$prefijo - 4634238459'),
      ],
      estadosDispositivo: d.estadosDispositivo,
      estadosOrden: d.estadosOrden,
    );
  }

  @override
  Future<DeviceInfo?> fetchDispositivoChequeo(WorkOrder w, ItemCombo d) async {
    final m = (await super.fetchDetalleChequeo(w)).dispositivo!;
    return DeviceInfo(
      dispositivo: d.descripcion, serie: m.serie, unidad: m.unidad,
      modelo: m.modelo, vid: m.vid, ip: '10.0.0.1', simCard: '123',
      ubicacion: m.ubicacion, servidor: m.servidor, firmware: m.firmware,
      script: m.script, apn: m.apn, tipo: tipo, activacion: 'ACT',
      respuesta: 'RESP');
  }
}
