import 'dart:convert';
import 'dart:math';

/// Credenciales de servicio de ApiTaller (`POST /Login`), ofuscadas para que
/// no queden en texto plano dentro del APK ni del JS de la versión web.
///
/// Importante: es ofuscación, no cifrado. Todo lo necesario para leerlas viaja
/// dentro de la app, así que alguien con tiempo puede recuperarlas; solo evita
/// que aparezcan con una búsqueda de texto. La solución real es que el
/// servidor guarde estas credenciales (ver specs/001-login-https/plan.md).
///
/// El texto ofuscado (`API_CREDENCIAL`) se genera con:
///
/// ```bash
/// dart run tool/ofuscar_credencial.dart config/desa.json
/// ```
class CredencialServicio {
  const CredencialServicio(this.usuario, this.clave);

  final String usuario;
  final String clave;

  static const _largoSemilla = 16;

  // Sal fija de la app: sin ella, el texto de API_CREDENCIAL no basta para
  // recuperar las credenciales.
  static const _sal = <int>[
    0x60, 0x7f, 0xe7, 0xae, 0xb2, 0x33, 0x2b, 0x45, //
    0x50, 0x79, 0x3d, 0x2e, 0xbf, 0x58, 0x6e, 0x7f, //
    0x06, 0x28, 0xb9, 0x6d, 0xc8, 0xec, 0xe7, 0x9e, //
    0x94, 0xa4, 0xe8, 0x06, 0x27, 0xd8, 0x49, 0xfa, //
  ];

  /// Texto para `API_CREDENCIAL`. Cada llamada da un resultado distinto
  /// (semilla aleatoria).
  String ofuscar([Random? random]) {
    final r = random ?? Random.secure();
    final semilla = List<int>.generate(_largoSemilla, (_) => r.nextInt(256));
    final datos = utf8.encode(jsonEncode([usuario, clave]));
    return base64Url.encode([
      ...semilla,
      for (var i = 0; i < datos.length; i++) datos[i] ^ _mascara(semilla, i),
    ]);
  }

  /// Lee un texto generado por [ofuscar]; `null` si está vacío o no es válido.
  static CredencialServicio? leer(String texto) {
    if (texto.isEmpty) return null;
    try {
      final bytes = base64Url.decode(texto);
      if (bytes.length <= _largoSemilla) return null;
      final semilla = bytes.sublist(0, _largoSemilla);
      final datos = [
        for (var i = _largoSemilla; i < bytes.length; i++)
          bytes[i] ^ _mascara(semilla, i - _largoSemilla),
      ];
      final par = jsonDecode(utf8.decode(datos));
      if (par is! List || par.length != 2) return null;
      final [usuario, clave] = par;
      if (usuario is! String || clave is! String) return null;
      return CredencialServicio(usuario, clave);
    } on FormatException {
      return null;
    }
  }

  static int _mascara(List<int> semilla, int i) =>
      semilla[i % semilla.length] ^ _sal[i % _sal.length] ^ ((i * 31) & 0xff);
}
