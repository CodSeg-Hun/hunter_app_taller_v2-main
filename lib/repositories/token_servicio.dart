import 'dart:convert';

import 'api_client.dart';
import 'json_campos.dart';

/// Token de ApiTaller (`POST /Login` con las credenciales de servicio) en
/// caché:
///
/// - Se reutiliza mientras no venza (campo `exp` del JWT, con [margen]).
/// - Si el token no trae `exp`, se reutiliza hasta que alguien llame a
///   [invalidar] (p. ej. tras un 401).
/// - Las peticiones simultáneas comparten una sola llamada a `/Login`.
///
/// Es un token de SERVICIO (igual para cualquier usuario), por eso se puede
/// compartir entre el login y los repositorios.
class TokenServicio {
  TokenServicio({
    required this.loginUrl,
    required this.usuarioApi,
    required this.claveApi,
    required this.api,
    this.margen = const Duration(seconds: 60),
    DateTime Function()? clock,
  }) : _now = clock ?? DateTime.now;

  final Uri loginUrl;
  final String usuarioApi;
  final String claveApi;

  /// Un token que vence antes de `ahora + margen` se considera vencido.
  final Duration margen;

  final ApiClient api;
  final DateTime Function() _now;

  static const errorServicio =
      'La app no pudo autenticarse con el servicio. Contacta a soporte.';

  String? _token;
  DateTime? _vence;
  Future<String>? _enCurso;

  /// Token vigente: el de la caché o uno nuevo.
  Future<String> obtener() {
    final t = _token;
    if (t != null && _vigente) return Future.value(t);
    return _enCurso ??= _pedir().whenComplete(() => _enCurso = null);
  }

  /// Descarta el token en caché. Si se pasa [token], solo se descarta si
  /// sigue siendo el mismo (otra petición pudo haberlo renovado ya).
  void invalidar([String? token]) {
    if (token != null && token != _token) return;
    _token = null;
    _vence = null;
  }

  bool get _vigente {
    final v = _vence;
    return v == null || _now().add(margen).isBefore(v);
  }

  Future<String> _pedir() async {
    if (usuarioApi.isEmpty || claveApi.isEmpty) {
      throw const ApiException(
        'Falta configurar las credenciales del servicio (config/desa.json).',
      );
    }
    final dynamic data;
    try {
      data = await api.post(loginUrl, {
        'usuarioAPI': usuarioApi,
        'passAPI': claveApi,
      });
    } on ApiException catch (e) {
      // Con código HTTP (ApiTaller responde 500 ante credenciales inválidas):
      // el usuario no puede corregirlo. Sin código (red, timeout, circuito
      // abierto): se muestra tal cual.
      if (e.statusCode != null) {
        throw ApiException(errorServicio, statusCode: e.statusCode);
      }
      rethrow;
    }
    final token = texto(decodificarJson(data), 'Token');
    if (token.isEmpty) throw const ApiException(errorServicio);
    _token = token;
    _vence = vencimiento(token);
    return token;
  }

  /// Fecha de vencimiento (`exp`) de un JWT, o `null` si no es un JWT o no
  /// la trae. No verifica la firma: solo se usa para saber cuándo renovar.
  static DateTime? vencimiento(String token) {
    final partes = token.split('.');
    if (partes.length != 3) return null;
    try {
      final payload = utf8.decode(
        base64Url.decode(base64Url.normalize(partes[1])),
      );
      final exp = campo(jsonDecode(payload), 'exp');
      if (exp is! num) return null;
      return DateTime.fromMillisecondsSinceEpoch(
        (exp * 1000).toInt(),
        isUtc: true,
      );
    } on FormatException {
      return null;
    }
  }
}
