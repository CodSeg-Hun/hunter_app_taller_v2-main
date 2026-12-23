import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app_taller_lt/core/app_config.dart';
import 'package:app_taller_lt/models/photo_item.dart';
import 'package:app_taller_lt/models/reception_models.dart';
import 'package:app_taller_lt/models/session_models.dart';
import 'package:app_taller_lt/models/subsidiaria.dart';
import 'package:app_taller_lt/repositories/api_client.dart';
import 'package:app_taller_lt/repositories/app_repositories.dart';
import 'package:app_taller_lt/repositories/mock_taller_repository.dart';
import 'package:app_taller_lt/repositories/recepcion_mapper.dart';
import 'package:app_taller_lt/screens/reception/reception_detail_screen.dart';
import 'package:app_taller_lt/screens/reception/reception_search_screen.dart';
import 'package:app_taller_lt/screens/reception/tabs/photos_tab.dart';
import 'package:app_taller_lt/state/reception_form.dart';

/// Pruebas de widget del flujo de Recepción (specs 002 v2, 004 y 005 v4).
/// Datos ficticios; no se llama a ningún servidor.

/// PNG de 1×1 px válido (las fotos del formulario).
final _png = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==',
);

final _orden = RecepcionMapper.orden({
  'ordenservicio': 'OS1099000001',
  'idOrdenServicio': '200001',
  'identificacion': '0900000001',
  'cliente': 'CLIENTE DE PRUEBA S.A.',
  'placa': 'ABC-1234',
});

/// Repositorio falso: registra lo que se envía y responde lo que diga la prueba.
class _Repo extends MockTallerRepository {
  final enviados = <Map<String, String>>[];
  Object? errorAlGuardar;
  bool requiereCriterio = true;
  void Function()? alBuscar;

  /// La OS ya no aparece en ConsultaRecepcion (ya recepcionada).
  bool osRecepcionada = false;

  @override
  bool get recepcionRequiereCriterio => requiereCriterio;

  @override
  Future<List<ServiceOrder>> searchOrders({
    String placa = '',
    String identificacion = '',
    String os = '',
  }) async {
    alBuscar?.call();
    return osRecepcionada ? const [] : [_orden];
  }

  @override
  Future<List<Accessory>> fetchAccesorios(ServiceOrder order) async => [
    Accessory('RADIO', codigo: 'A1'),
  ];

  final fotos = <int>[];
  Completer<void>? bloquearFoto2;
  ApiException? errorFoto2;
  int intentosGuardar = 0;

  /// Sin la latencia simulada del repositorio de ejemplo.
  @override
  Future<void> enviarFoto({
    required String orden,
    required String usuario,
    required String subsidiaria,
    required int secuencial,
    required String base64,
    String comentario = '',
  }) async {
    if (secuencial == 2) {
      await bloquearFoto2?.future;
      final e = errorFoto2;
      if (e != null) throw e;
    }
    fotos.add(secuencial);
  }

  /// Detiene GenerarDocumentoPdf hasta completarlo (tarda segundos en Desa).
  Completer<void>? bloquearActa;
  int actas = 0;

  @override
  Future<String> generarDocumentoPdf(Map<String, String> dto) async {
    actas++;
    await bloquearActa?.future;
    return 'Generada';
  }

  @override
  Future<String> guardarRecepcion(Map<String, String> dto) async {
    intentosGuardar++;
    final e = errorAlGuardar;
    if (e != null) throw e;
    enviados.add(dto);
    return 'GRABADO CORRECTAMENTE';
  }
}

late _Repo _repo;

ReceptionForm _form({int fotos = 3}) {
  final f = ReceptionForm(_orden);
  for (var i = 0; i < fotos; i++) {
    f.fotos.add(PhotoItem(bytes: _png));
  }
  return f;
}

/// Abre el detalle desde una página anfitriona y devuelve con qué valor se
/// cerró (true = recepción guardada).
class _Anfitrion extends StatefulWidget {
  const _Anfitrion({required this.form});

  final ReceptionForm form;

  @override
  State<_Anfitrion> createState() => _AnfitrionState();
}

bool? _resultado;
bool _cerrado = false;

class _AnfitrionState extends State<_Anfitrion> {
  @override
  Widget build(BuildContext context) => Scaffold(
    body: Center(
      child: ElevatedButton(
        onPressed: () async {
          _resultado = await Navigator.push<bool>(
            context,
            MaterialPageRoute(
              builder: (_) => ReceptionDetailScreen(
                order: _orden,
                form: widget.form,
                leerUbicacion: () async =>
                    (latitud: '-2.1709979', longitud: '-79.9223592'),
              ),
            ),
          );
          _cerrado = true;
        },
        child: const Text('abrir'),
      ),
    ),
  );
}

Future<void> _abrirDetalle(WidgetTester t, ReceptionForm form) async {
  await t.binding.setSurfaceSize(const Size(1000, 900));
  addTearDown(() => t.binding.setSurfaceSize(null));
  await t.pumpWidget(MaterialApp(home: _Anfitrion(form: form)));
  await t.tap(find.text('abrir'));
  await t.pumpAndSettle();
}

/// Campos de la búsqueda (spec 002 v2): solo Identificación y OS.
Finder _campos() => find.byType(TextField);
Finder _campoIdentificacion() => _campos().at(0);
Finder _campoOs() => _campos().at(1);

ButtonStyleButton _botonBuscar(WidgetTester t) => t.widget<ButtonStyleButton>(
  find.ancestor(
    of: find.text('Buscar'),
    matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
  ),
);

void main() {
  setUp(() {
    // Estas pruebas recorren las ventanas técnicas (JSON y respuesta).
    AppConfig.modoDebug = true;
    _repo = _Repo();
    Repositories.taller = _repo;
    Repositories.session = UserSession(
      token: 't',
      usuario: 'prueba',
      nombre: 'USUARIO DE PRUEBA',
      rol: 'T',
      pantallas: RolePermissions.pantallasDe('T')!,
      subsidiaria: Subsidiaria.ecuador,
      usuarioId: '5001',
    );
    _resultado = null;
    _cerrado = false;
  });

  tearDown(() {
    AppConfig.modoDebug = false;
    Repositories.taller = const MockTallerRepository();
    Repositories.session = null;
    ReceptionSection.detalle = ReceptionSection.detallePorDefecto;
  });

  group('Versión del usuario final (sin ventanas técnicas)', () {
    setUp(() => AppConfig.modoDebug = false);

    testWidgets('Finalizar envía directo, sin mostrar el JSON', (t) async {
      await _abrirDetalle(t, _form());
      await t.tap(find.text('Finalizar recepción'));
      await t.pumpAndSettle();

      expect(find.text('JSON a enviar'), findsNothing);
      expect(find.text('Recepción registrada'), findsOneWidget);
      expect(_repo.enviados, hasLength(1));
    });

    testWidgets('sin las 3 fotos: solo avisa y no envía', (t) async {
      await _abrirDetalle(t, _form(fotos: 1));
      await t.tap(find.text('Finalizar recepción'));
      await t.pumpAndSettle();

      expect(find.text('JSON a enviar'), findsNothing);
      expect(find.text('Faltan 2 fotos para enviar.'), findsOneWidget);
      await t.tap(find.text('Aceptar'));
      await t.pumpAndSettle();
      expect(_repo.enviados, isEmpty);
      expect(_cerrado, isFalse, reason: 'sigue en el detalle');
    });
  });

  group('Detalle: vista previa y envío', () {
    testWidgets('Finalizar muestra el JSON y NO envía hasta pulsar Enviar', (
      t,
    ) async {
      await _abrirDetalle(t, _form());
      await t.tap(find.text('Finalizar recepción'));
      await t.pumpAndSettle();

      expect(find.text('JSON a enviar'), findsOneWidget);
      expect(
        find.textContaining('"ordenServicio": "OS1099000001"'),
        findsOneWidget,
      );
      expect(_repo.enviados, isEmpty);

      await t.tap(find.text('Cancelar'));
      await t.pumpAndSettle();
      expect(_repo.enviados, isEmpty);
      expect(find.text('Finalizar recepción'), findsOneWidget);
      expect(_cerrado, isFalse, reason: 'sigue en el detalle');
    });

    testWidgets('sin las 3 fotos, Enviar está deshabilitado', (t) async {
      await _abrirDetalle(t, _form(fotos: 1));
      await t.tap(find.text('Finalizar recepción'));
      await t.pumpAndSettle();

      expect(find.text('Faltan 2 fotos para enviar.'), findsOneWidget);
      final enviar = t.widget<ButtonStyleButton>(
        find.ancestor(
          of: find.text('Enviar'),
          matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
        ),
      );
      expect(enviar.onPressed, isNull);
    });

    Future<void> enviar(WidgetTester t, ReceptionForm form) async {
      await _abrirDetalle(t, form);
      await t.tap(find.text('Finalizar recepción'));
      await t.pumpAndSettle();
      await t.tap(find.text('Enviar'));
      await t.pump(); // se abre la ventana de envío
    }

    testWidgets('envío EN LÍNEA: ventana con pasos; fotos y luego guardar', (
      t,
    ) async {
      _repo.bloquearFoto2 = Completer<void>();
      await enviar(t, _form());

      expect(find.text('Enviando recepción'), findsOneWidget);
      expect(find.text('Foto 1 de 3'), findsOneWidget);
      expect(find.text('Guardando recepción'), findsOneWidget);
      expect(find.byType(LinearProgressIndicator), findsOneWidget);
      expect(_repo.enviados, isEmpty, reason: 'aún no se guarda');
      expect(_cerrado, isFalse);

      _repo.bloquearFoto2!.complete();
      await t.pumpAndSettle();

      expect(_repo.fotos, [1, 2, 3]);
      expect(_repo.enviados.single['ordenServicio'], 'OS1099000001');
      expect(find.text('Recepción registrada'), findsOneWidget);
      expect(
        find.textContaining('3/3 fotos · GRABADO CORRECTAMENTE'),
        findsOneWidget,
      );

      await t.tap(find.text('Aceptar'));
      await t.pumpAndSettle();

      // El acta ya existe: se revisa (opcional) y se firma, como en Salida.
      expect(find.text('Acta de Recepción · OS1099000001'), findsOneWidget);
      await t.tap(find.text('Generar recepción'));
      await t.pumpAndSettle();

      // Modo debug: se ve la respuesta de GenerarDocumentoPdf.
      expect(find.text('Respuesta del servidor'), findsOneWidget);
      await t.tap(find.text('Cerrar'));
      await t.pumpAndSettle();

      expect(_cerrado, isTrue);
      expect(_resultado, isTrue, reason: 'la búsqueda se limpia');
    });

    testWidgets(
      'mientras se genera el acta: aviso, Finalizar bloqueado y un solo cierre',
      (t) async {
        _repo.bloquearActa = Completer<void>();
        await enviar(t, _form());
        await t.pumpAndSettle();
        await t.tap(find.text('Aceptar'));
        await t.pumpAndSettle();
        await t.tap(find.text('Generar recepción'));
        await t.pump();
        await t.pump();

        expect(find.text('Generando recepción…'), findsOneWidget);
        final finalizar = t.widget<ButtonStyleButton>(
          find.ancestor(
            of: find.text('Enviando…'),
            matching: find.byWidgetPredicate((w) => w is ButtonStyleButton),
          ),
        );
        expect(finalizar.onPressed, isNull, reason: 'no se puede reenviar');

        _repo.bloquearActa!.complete();
        await t.pumpAndSettle();
        await t.tap(find.text('Cerrar')); // respuesta (modo debug)
        await t.pumpAndSettle();
        expect(_repo.intentosGuardar, 1);
        expect(_repo.actas, 1);
        expect(_cerrado, isTrue);
        expect(_resultado, isTrue);
        expect(t.takeException(), isNull);
      },
    );

    testWidgets('foto con error: se guarda igual y se advierte cuál', (
      t,
    ) async {
      _repo.errorFoto2 = const ApiException('Error del servidor (500).');
      await enviar(t, _form());
      await t.pumpAndSettle();

      expect(_repo.fotos, [1, 3], reason: 'la 2 no se reintenta');
      expect(_repo.enviados, hasLength(1));
      expect(find.textContaining('2/3 fotos'), findsOneWidget);
      expect(
        find.text('No se pudo enviar la foto 2: Error del servidor (500).'),
        findsOneWidget,
      );
    });

    testWidgets(
      'error 500 y la OS sigue en la consulta: no se creó; deja reenviar',
      (t) async {
        _repo.errorAlGuardar = const ApiException(
          'Error del servidor (500).',
          statusCode: 500,
        );
        final form = _form()..odometro = '45210';
        await enviar(t, form);
        await t.pumpAndSettle();

        expect(find.text('No se pudo registrar'), findsOneWidget);
        expect(find.textContaining('No se registró'), findsOneWidget);
        expect(_repo.intentosGuardar, 1, reason: 'sin reintento automático');

        await t.tap(find.text('Cerrar'));
        await t.pumpAndSettle();
        expect(_cerrado, isFalse, reason: 'sigue en el detalle');
        expect(form.odometro, '45210');
        expect(find.text('Finalizar recepción'), findsOneWidget);
      },
    );

    testWidgets(
      'error 500 y la OS ya no está en la consulta: registrada y bloqueada',
      (t) async {
        _repo.errorAlGuardar = const ApiException(
          'Error del servidor (500).',
          statusCode: 500,
        );
        _repo.alBuscar = () => _repo.osRecepcionada = _repo.intentosGuardar > 0;
        await enviar(t, _form());
        await t.pumpAndSettle();
        expect(find.text('Recepción registrada'), findsOneWidget);
      },
    );

    testWidgets('la OS ya tiene recepción: no envía y vuelve a la búsqueda', (
      t,
    ) async {
      _repo.osRecepcionada = true;
      await enviar(t, _form());
      await t.pumpAndSettle();

      expect(find.text('La OS ya tiene recepción'), findsOneWidget);
      expect(_repo.fotos, isEmpty);
      expect(_repo.intentosGuardar, 0);

      await t.tap(find.text('Aceptar'));
      await t.pumpAndSettle();
      expect(_resultado, isTrue, reason: 'vuelve y limpia la búsqueda');
    });
  });

  group('Spec 005 · máximo 10 fotos', () {
    testWidgets('con 10 fotos se oculta Agregar y muestra 10/10', (t) async {
      final form = _form(fotos: 10);
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PhotosTab(form: form)),
        ),
      );
      expect(find.text('10/10'), findsOneWidget);
      expect(find.text('Agregar'), findsNothing);
    });

    testWidgets('con menos de 10 se puede agregar', (t) async {
      await t.pumpWidget(
        MaterialApp(
          home: Scaffold(body: PhotosTab(form: _form(fotos: 3))),
        ),
      );
      expect(find.text('3/10'), findsOneWidget);
      expect(find.text('Agregar'), findsOneWidget);
    });
  });

  group('HU-3 · Búsqueda limpia tras guardar', () {
    /// Detalle simulado: cierra con [guardado] como lo hace el real.
    Widget Function(ServiceOrder) stub(bool? guardado) =>
        (o) => Scaffold(
          body: Builder(
            builder: (ctx) => ElevatedButton(
              onPressed: () => Navigator.pop(ctx, guardado),
              child: const Text('cerrar detalle'),
            ),
          ),
        );

    Future<void> buscarYAbrir(WidgetTester t) async {
      await t.binding.setSurfaceSize(const Size(1000, 900));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        const MaterialApp(home: Scaffold(body: ReceptionSection())),
      );
      await t.pumpAndSettle();
      expect(
        find.text('Ingresa identificación u OS para buscar.'),
        findsOneWidget,
      );

      await t.tap(find.byTooltip('Mostrar filtros'));
      await t.pumpAndSettle();
      await t.enterText(_campoOs(), '1099000001');
      await t.pump(); // Buscar se habilita al escribir (HU-5)
      await t.tap(find.text('Buscar'));
      await t.pumpAndSettle();
      expect(find.text('OS1099000001'), findsOneWidget);
      expect(find.text('OS: 1099000001'), findsOneWidget, reason: 'chip');

      await t.tap(find.text('OS1099000001'));
      await t.pumpAndSettle();
      await t.tap(find.text('cerrar detalle'));
      await t.pumpAndSettle();
    }

    testWidgets('guardado exitoso: filtros, chips y resultados se limpian', (
      t,
    ) async {
      ReceptionSection.detalle = stub(true);
      await buscarYAbrir(t);

      expect(find.text('OS1099000001'), findsNothing);
      expect(find.text('OS: 1099000001'), findsNothing);
      expect(
        find.text('Ingresa identificación u OS para buscar.'),
        findsOneWidget,
      );
      await t.tap(find.byTooltip('Mostrar filtros'));
      await t.pumpAndSettle();
      for (final f in t.widgetList<TextField>(find.byType(TextField))) {
        expect(f.controller?.text ?? '', isEmpty);
      }
    });

    testWidgets('sin guardar (atrás / cancelar): la búsqueda se conserva', (
      t,
    ) async {
      ReceptionSection.detalle = stub(null);
      await buscarYAbrir(t);

      expect(find.text('OS1099000001'), findsOneWidget);
      expect(find.text('OS: 1099000001'), findsOneWidget);
    });

    testWidgets('demo (sin API): tras guardar vuelve al listado completo', (
      t,
    ) async {
      _repo.requiereCriterio = false;
      ReceptionSection.detalle = stub(true);
      await t.binding.setSurfaceSize(const Size(1000, 900));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        const MaterialApp(home: Scaffold(body: ReceptionSection())),
      );
      await t.pumpAndSettle();
      await t.tap(find.textContaining('OS10').first);
      await t.pumpAndSettle();
      await t.tap(find.text('cerrar detalle'));
      await t.pumpAndSettle();
      expect(
        find.textContaining('Mostrando todos los registros'),
        findsOneWidget,
      );
    });
  });

  group('Spec 002 v2 · filtros de Recepción (HU-4, HU-5)', () {
    Future<void> abrirFiltros(WidgetTester t) async {
      await t.binding.setSurfaceSize(const Size(1000, 900));
      addTearDown(() => t.binding.setSurfaceSize(null));
      await t.pumpWidget(
        const MaterialApp(home: Scaffold(body: ReceptionSection())),
      );
      await t.pumpAndSettle();
      await t.tap(find.byTooltip('Mostrar filtros'));
      await t.pumpAndSettle();
    }

    testWidgets('HU-4: no hay filtro por placa; solo Identificación y OS', (
      t,
    ) async {
      await abrirFiltros(t);
      expect(find.text('Placa/Serie'), findsNothing);
      expect(find.text('Identificación'), findsWidgets);
      expect(find.text('OS'), findsWidgets);
      expect(_campos(), findsNWidgets(2));
    });

    testWidgets('HU-5: Buscar deshabilitado sin Identificación ni OS', (
      t,
    ) async {
      await abrirFiltros(t);
      expect(_botonBuscar(t).onPressed, isNull);

      await t.enterText(_campoIdentificacion(), '   ');
      await t.pump();
      expect(_botonBuscar(t).onPressed, isNull, reason: 'solo espacios');
    });

    testWidgets(
      'HU-5: se habilita con Identificación y se deshabilita al borrar',
      (t) async {
        await abrirFiltros(t);
        await t.enterText(_campoIdentificacion(), '0900000001');
        await t.pump();
        expect(_botonBuscar(t).onPressed, isNotNull);

        await t.enterText(_campoIdentificacion(), '');
        await t.pump();
        expect(_botonBuscar(t).onPressed, isNull);
      },
    );

    testWidgets('HU-5: se habilita con la OS y busca', (t) async {
      await abrirFiltros(t);
      await t.enterText(_campoOs(), '1099000001');
      await t.pump();
      expect(_botonBuscar(t).onPressed, isNotNull);

      await t.tap(find.text('Buscar'));
      await t.pumpAndSettle();
      expect(find.text('OS1099000001'), findsOneWidget);
    });

    testWidgets('HU-5: Enter en OS sin criterio no busca', (t) async {
      var busquedas = 0;
      _repo.alBuscar = () => busquedas++;
      await abrirFiltros(t);
      await t.enterText(_campoOs(), '  ');
      await t.testTextInput.receiveAction(TextInputAction.done);
      await t.pumpAndSettle();
      expect(busquedas, 0);
      expect(
        find.text('Ingresa placa, identificación u OS para buscar.'),
        findsNothing,
        reason: 'el mensaje ya no menciona la placa',
      );
      expect(
        find.text('Ingresa identificación u OS para buscar.'),
        findsOneWidget,
      );
    });
  });
}
