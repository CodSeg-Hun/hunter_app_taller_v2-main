import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_taller_lt/screens/salida/salida_screen.dart';

/// Celular en horizontal (A24, 25/11/2026: "Bottom overflowed by 43 pixels"
/// en Salida con el filtro abierto): la pantalla no debe desbordar.
Future<void> _montar(WidgetTester tester, Size tam, Widget pantalla) async {
  tester.view.physicalSize = tam;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(MaterialApp(
    home: Scaffold(
      appBar: AppBar(title: const Text('Pantalla')),
      body: pantalla,
      bottomNavigationBar: NavigationBar(
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'Inicio'),
          NavigationDestination(icon: Icon(Icons.exit_to_app), label: 'Salida'),
        ],
      ),
    ),
  ));
}

void main() {
  for (final (nombre, tam) in [
    ('horizontal', const Size(800, 360)),
    ('vertical', const Size(400, 800)),
  ]) {
    testWidgets('Salida en $nombre con el filtro abierto no desborda',
        (tester) async {
      await _montar(tester, tam, const SalidaScreen());
      await tester.tap(find.byTooltip('Mostrar filtros'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('Buscar'), findsOneWidget);
      // En horizontal el mensaje queda abajo: se llega desplazando.
      await tester.scrollUntilVisible(
        find.text('Elige las fechas y pulsa Buscar.'),
        100,
        scrollable: find.byType(Scrollable).first,
      );
      expect(find.text('Elige las fechas y pulsa Buscar.'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
