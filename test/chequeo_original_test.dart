import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_taller_lt/models/session_models.dart';
import 'package:app_taller_lt/models/subsidiaria.dart';
import 'package:app_taller_lt/repositories/app_repositories.dart';
import 'package:app_taller_lt/screens/main_shell.dart';

/// Pantalla original de Chequeo con datos de ejemplo, junto a la conectada.

UserSession _sesion(String rol) => UserSession(
  token: 't',
  usuario: 'prueba',
  nombre: 'USUARIO DE PRUEBA',
  rol: rol,
  pantallas: RolePermissions.pantallasDe(rol)!,
  subsidiaria: Subsidiaria.ecuador,
  usuarioId: '5001',
);

void main() {
  setUpAll(Repositories.bootstrap);

  Future<void> abrir(WidgetTester tester, String rol) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: MainShell(session: _sesion(rol))),
    );
    // Deja terminar las cargas de ejemplo de todas las secciones.
    await tester.pump(const Duration(seconds: 2));
  }

  testWidgets('con Chequeo: "Original" está oculta', (tester) async {
    await abrir(tester, 't');
    final etiquetas = tester
        .widgetList<NavigationDestination>(find.byType(NavigationDestination))
        .map((d) => d.label);
    expect(etiquetas, ['Recepción', 'Chequeos']);
    expect(find.text('Original'), findsNothing);
  });

  testWidgets('sin Chequeo no aparece', (tester) async {
    await abrir(tester, 'R');
    expect(find.text('Original'), findsNothing);
  });
}
