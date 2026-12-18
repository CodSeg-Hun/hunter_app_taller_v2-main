import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hunter_demo/core/credencial_servicio.dart';

void main() {
  group('CredencialServicio', () {
    const original = CredencialServicio('SVCUSUARIO', r'cl@ve%9"ñ');

    test('ofuscar → leer devuelve las mismas credenciales', () {
      final leida = CredencialServicio.leer(original.ofuscar());
      expect(leida?.usuario, original.usuario);
      expect(leida?.clave, original.clave);
    });

    test('el texto ofuscado no contiene las credenciales en claro', () {
      final texto = original.ofuscar();
      final bytes = latin1.decode(base64Url.decode(texto));
      for (final s in [texto, bytes]) {
        expect(s, isNot(contains(original.usuario)));
        expect(s, isNot(contains(original.clave)));
      }
    });

    test('cada ofuscación es distinta (semilla aleatoria)', () {
      expect(original.ofuscar(), isNot(original.ofuscar()));
    });

    test('vacío o inválido → null', () {
      expect(CredencialServicio.leer(''), isNull);
      expect(CredencialServicio.leer('no es base64 *'), isNull);
      expect(CredencialServicio.leer(base64Url.encode([1, 2, 3])), isNull);
      expect(
        CredencialServicio.leer(base64Url.encode(List.filled(40, 7))),
        isNull,
      );
    });

    test('un texto alterado no devuelve credenciales distintas', () {
      final bytes = base64Url.decode(original.ofuscar());
      bytes[bytes.length - 1] ^= 0xff;
      final leida = CredencialServicio.leer(base64Url.encode(bytes));
      expect(leida == null || leida.clave != original.clave, isTrue);
    });
  });
}
