import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_taller_lt/models/session_models.dart';
import 'package:app_taller_lt/models/subsidiaria.dart';
import 'package:app_taller_lt/models/workshop_models.dart';
import 'package:app_taller_lt/repositories/app_repositories.dart';
import 'package:app_taller_lt/repositories/mock_taller_repository.dart';
import 'package:app_taller_lt/screens/asignacion/asignacion_screen.dart';
import 'package:app_taller_lt/screens/chequeo/chequeo_screen.dart';

/// Pedido del usuario (13/11/2026): Novedad y Asignación solo consultan
/// cuando el usuario pulsa Buscar (antes buscaban solas al abrir y en
/// producción salía "El servidor no respondió").

class _Repo extends MockTallerRepository {
  int consultas = 0;

  @override
  Future<List<WorkOrder>> fetchAsignacion({
    String os = '',
    String taller = '',
    bool soloRecepcionada = false,
    DateTime? desde,
    DateTime? hasta,
  }) {
    consultas++;
    return super.fetchAsignacion(
      os: os,
      taller: taller,
      soloRecepcionada: soloRecepcionada,
      desde: desde,
      hasta: hasta,
    );
  }
}

void main() {
  late _Repo repo;

  setUp(() {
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
    Repositories.taller = const MockTallerRepository();
    Repositories.session = null;
  });

  testWidgets('Novedad: al abrir no busca; solo con Buscar', (t) async {
    t.view.physicalSize = const Size(1200, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(const MaterialApp(home: Scaffold(body: ChequeoScreen())));
    await t.pumpAndSettle();

    await t.tap(find.text('Novedad'));
    await t.pumpAndSettle();
    expect(repo.consultas, 0, reason: 'abrir Novedad no consulta');
    expect(find.text('Elige los filtros y pulsa Buscar.'), findsOneWidget);

    await t.tap(find.byIcon(Icons.tune).last); // abre los filtros
    await t.pumpAndSettle();
    await t.tap(find.text('Buscar').last);
    await t.pumpAndSettle();
    expect(repo.consultas, 1);
    expect(find.text('Elige los filtros y pulsa Buscar.'), findsNothing);
  });

  testWidgets('Asignación: al abrir no busca; solo con Buscar', (t) async {
    t.view.physicalSize = const Size(1200, 1600);
    t.view.devicePixelRatio = 1;
    addTearDown(t.view.reset);
    await t.pumpWidget(
        const MaterialApp(home: Scaffold(body: AsignacionScreen())));
    await t.pumpAndSettle();
    expect(repo.consultas, 0, reason: 'abrir Asignación no consulta');
    expect(find.text('Elige los filtros y pulsa Buscar.'), findsOneWidget);

    await t.tap(find.byIcon(Icons.tune));
    await t.pumpAndSettle();
    await t.tap(find.text('Buscar'));
    await t.pumpAndSettle();
    expect(repo.consultas, 1);

    // Limpiar deja la lista vacía y no vuelve a consultar.
    await t.tap(find.byIcon(Icons.tune));
    await t.pumpAndSettle();
    await t.tap(find.text('Limpiar'));
    await t.pumpAndSettle();
    expect(repo.consultas, 1);
    expect(find.text('Elige los filtros y pulsa Buscar.'), findsOneWidget);
  });
}
