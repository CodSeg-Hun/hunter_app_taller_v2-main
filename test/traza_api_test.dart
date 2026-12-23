import 'package:flutter_test/flutter_test.dart';
import 'package:app_taller_lt/repositories/traza_api.dart';

/// La traza de API (spec 005, HU-6) muestra lo enviado y lo devuelto sin
/// claves, tokens ni imágenes completas.
void main() {
  group('TrazaApi.url', () {
    test('oculta password en la query', () {
      final u = Uri.parse(
        'https://x/LoginTaller?usuario=ana&password=secreta&subsidiaria=2',
      );
      final t = TrazaApi.url(u);
      expect(t, contains('usuario=ana'));
      expect(t, contains('password=***'));
      expect(t, isNot(contains('secreta')));
    });
  });

  group('TrazaApi.cuerpo', () {
    test('oculta passAPI y password; resume archivobit', () {
      final t = TrazaApi.cuerpo({
        'usuarioAPI': 'svc',
        'passAPI': 'clave-servicio',
        'password': 'x',
        'archivobit': 'A' * 5000,
        'orden': '3461846',
      });
      expect(t, isNot(contains('clave-servicio')));
      expect(t, contains('"passAPI":"***"'));
      expect(t, contains('"password":"***"'));
      expect(t, contains('<base64 5000 caracteres>'));
      expect(t, contains('"orden":"3461846"'));
    });

    test('resume la firma; vacía queda vacía', () {
      expect(TrazaApi.cuerpo({'firma': 'B' * 3000}),
          contains('<base64 3000 caracteres>'));
      expect(TrazaApi.cuerpo({'firma': ''}), '{"firma":""}');
    });

    test('sin cuerpo', () => expect(TrazaApi.cuerpo(null), ''));
  });

  group('TrazaApi.respuesta', () {
    test('oculta el token devuelto por /Login', () {
      final t = TrazaApi.respuesta(
        '{"usuario":"svc","token":"eyJhbGciOi.abc.def"}',
      );
      expect(t, isNot(contains('eyJhbGciOi')));
      expect(t, contains('"token":"***"'));
    });

    test('oculta el token aunque venga serializado como texto', () {
      final t = TrazaApi.respuesta(r'"{\"Token\":\"eyJ.abc.def\"}"');
      expect(t, isNot(contains('eyJ.abc.def')));
    });

    test('resume cadenas base64 largas y recorta respuestas enormes', () {
      final t = TrazaApi.respuesta('{"img":"${'Q' * 3000}"} ${'a b ' * 6000}');
      expect(t, contains('<base64 3000 caracteres>'));
      expect(t.length, lessThan(20200));
      expect(t, endsWith('caracteres más)'));
    });

    test('respuesta de error 500 se ve completa si es corta', () {
      const cuerpo =
          '{"isSuccess":false,"messages":["Ya existe la recepción"]}';
      expect(TrazaApi.respuesta(cuerpo), cuerpo);
    });
  });
}
