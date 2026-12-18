import 'dart:convert';

/// Formatea la traza de las llamadas al API: lo enviado y lo devuelto,
/// **sin** claves, tokens ni imágenes completas.
class TrazaApi {
  TrazaApi._();

  static const _ocultas = {'passapi', 'password', 'token'};
  static const _maximo = 20000;

  /// URL con las claves de la query ocultas (`LoginTaller?password=***`).
  static String url(Uri u) {
    if (u.queryParameters.isEmpty) return u.toString();
    final query = [
      for (final e in u.queryParameters.entries)
        '${e.key}=${_ocultas.contains(e.key.toLowerCase()) ? '***' : e.value}',
    ].join('&');
    return '${u.origin}${u.path}?$query';
  }

  /// Cuerpo enviado en JSON, con claves ocultas y las imágenes (`archivobit`,
  /// `firma`) resumidas.
  static String cuerpo(Object? body) {
    if (body == null) return '';
    if (body is! Map) return _base64(jsonEncode(body));
    return jsonEncode({
      for (final e in body.entries)
        e.key.toString(): switch (e.key.toString().toLowerCase()) {
          final k when _ocultas.contains(k) => '***',
          'archivobit' || 'firma' when e.value.toString().isNotEmpty =>
            '<base64 ${e.value.toString().length} caracteres>',
          _ => e.value,
        },
    });
  }

  /// Respuesta del servidor: token oculto, base64 resumido y recortada.
  static String respuesta(String texto) {
    var t = texto.replaceAllMapped(
      RegExp(r'(\\?"token\\?"\s*:\s*\\?")[^"\\]*', caseSensitive: false),
      (m) => '${m[1]}***',
    );
    t = _base64(t);
    if (t.length <= _maximo) return t;
    return '${t.substring(0, _maximo)}… (${t.length - _maximo} caracteres más)';
  }

  static String _base64(String t) => t.replaceAllMapped(
    RegExp(r'[A-Za-z0-9+/=]{500,}'),
    (m) => '<base64 ${m[0]!.length} caracteres>',
  );
}
