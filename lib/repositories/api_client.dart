import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import 'circuit_breaker.dart';
import '../core/app_config.dart';
import 'traza_api.dart';

/// Error de una llamada al backend, con un mensaje listo para mostrar.
class ApiException implements Exception {
  const ApiException(
    this.message, {
    this.statusCode,
    this.serverMessage,
    this.sinEnviar = false,
    this.cuerpo,
  });

  final String message;

  /// Código HTTP, si hubo respuesta.
  final int? statusCode;

  /// Campo `mensaje` del cuerpo de error, si el servidor lo envió.
  final String? serverMessage;

  /// La petición NO salió del teléfono (sin conexión, circuito abierto o URL
  /// rechazada): el servidor no la recibió, así que reintentarla no duplica
  /// nada.
  final bool sinEnviar;

  /// Cuerpo de la respuesta de error tal cual llegó (recortado), para saber
  /// qué falta.
  final String? cuerpo;

  /// Mensaje, código HTTP y cuerpo recibido, para mostrar qué respondió el
  /// servidor.
  String get detalle => [
    message,
    if (statusCode != null) 'HTTP $statusCode',
    if (!sinEnviar)
      'Cuerpo: ${(cuerpo ?? '').trim().isEmpty ? '(vacío)' : cuerpo}',
  ].join('\n');

  @override
  String toString() => message;
}

/// Cliente HTTP común de los repositorios de API: JSON UTF-8, HTTPS
/// obligatorio, timeout, token en `Authorization`, [CircuitBreaker] opcional
/// y errores convertidos en [ApiException].
class ApiClient {
  ApiClient({
    http.Client? client,
    this.tokenProvider,
    this.breaker,
    bool? allowInsecure,
  }) : _client = client ?? http.Client(),
       _allowInsecure = allowInsecure ?? kDebugMode;

  final http.Client _client;

  /// Compartirlo entre clientes del mismo backend para que todos "vean" la
  /// caída del servidor.
  final CircuitBreaker? breaker;

  /// Devuelve el token de la sesión activa (o `null` si no hay sesión).
  final String? Function()? tokenProvider;

  /// `http://` solo se acepta en debug, para pruebas contra un servidor local.
  final bool _allowInsecure;

  static const Duration timeout = Duration(seconds: 15);

  Future<dynamic> get(Uri url, {String? token, Duration? timeout}) =>
      send('GET', url, token: token, timeout: timeout);

  Future<dynamic> post(
    Uri url,
    Object body, {
    String? token,
    Duration? timeout,
    bool usarBreaker = true,
  }) => send(
    'POST',
    url,
    body: body,
    token: token,
    timeout: timeout,
    usarBreaker: usarBreaker,
  );

  /// Ejecuta la petición y devuelve el JSON decodificado (`null` si el cuerpo
  /// está vacío). [token] reemplaza al de [tokenProvider] en esta llamada.
  /// Lanza [ApiException] ante errores de red o códigos no 2xx. [timeout]
  /// reemplaza al de 15 s (p. ej. las fotos). Con [usarBreaker] en `false` la
  /// llamada ni pasa por el [breaker] ni cuenta para él.
  Future<dynamic> send(
    String method,
    Uri url, {
    Object? body,
    String? token,
    Duration? timeout,
    bool usarBreaker = true,
  }) async {
    if (url.scheme != 'https' && !(_allowInsecure && url.scheme == 'http')) {
      throw const ApiException(
        'La URL del servicio debe usar HTTPS.',
        sinEnviar: true,
      );
    }

    final req = http.Request(method, url);
    req.headers['Accept'] = 'application/json';
    final bearer = token ?? tokenProvider?.call();
    if (bearer != null && bearer.isNotEmpty) {
      req.headers['Authorization'] = 'Bearer $bearer';
    }
    if (body != null) {
      req.headers['Content-Type'] = 'application/json; charset=utf-8';
      req.body = jsonEncode(body);
    }

    _traza('[API] → $method ${TrazaApi.url(url)}');
    if (body != null) _traza('[API]   enviado: ${TrazaApi.cuerpo(body)}');

    final cb = usarBreaker ? breaker : null;
    if (cb != null && !cb.tryAcquire()) {
      _traza('[API] ← CIRCUITO ABIERTO: no se llamó al servidor');
      final s = cb.retryIn.inSeconds;
      throw ApiException(
        s > 0
            ? 'El servicio no está disponible. Intenta de nuevo en $s s.'
            : 'El servicio se está recuperando. Intenta de nuevo en unos segundos.',
        sinEnviar: true,
      );
    }

    final reloj = Stopwatch()..start();
    final http.Response res;
    try {
      res = await _client
          .send(req)
          .then(http.Response.fromStream)
          .timeout(timeout ?? ApiClient.timeout);
    } on TimeoutException {
      cb?.onFailure();
      _traza(
        '[API] ← TIMEOUT tras ${reloj.elapsedMilliseconds} ms · $method ${url.path}',
      );
      throw const ApiException('El servidor no respondió. Intenta de nuevo.');
    } on Exception catch (e) {
      cb?.onFailure();
      _traza(
        '[API] ← SIN CONEXIÓN tras ${reloj.elapsedMilliseconds} ms · $method ${url.path} · $e',
      );
      throw const ApiException(
        'No se pudo conectar con el servidor.',
        sinEnviar: true,
      );
    }
    _traza(
      '[API] ← HTTP ${res.statusCode} · ${reloj.elapsedMilliseconds} ms · '
      '$method ${url.path}',
    );
    final texto = TrazaApi.respuesta(
      utf8.decode(res.bodyBytes, allowMalformed: true),
    );
    _traza('[API]   respuesta: $texto');
    if (res.statusCode >= 500) {
      cb?.onFailure();
    } else {
      cb?.onSuccess();
    }

    dynamic data;
    if (res.bodyBytes.isNotEmpty) {
      try {
        data = jsonDecode(utf8.decode(res.bodyBytes));
      } on FormatException {
        // Cuerpo no JSON (p. ej. text/plain de GuardaRecepcionNuevo): se
        // devuelve el texto; los errores se resuelven por el código de estado.
        data = utf8.decode(res.bodyBytes, allowMalformed: true);
      }
    }

    if (res.statusCode < 200 || res.statusCode >= 300) {
      throw ApiException(
        'Error del servidor (${res.statusCode}).',
        statusCode: res.statusCode,
        serverMessage: _mensajeServidor(data),
        cuerpo: texto,
      );
    }
    return data;
  }

  /// Traza de cada llamada en el logcat: lo enviado y lo devuelto, sin token
  /// ni claves. Solo en debug o con MODO_DEBUG.
  static void _traza(String linea) {
    if (!kDebugMode && !AppConfig.modoDebug) return;
    // logcat corta cada línea en ~1000 caracteres: se parte en trozos
    // `[API]~ ` para poder reconstruir la respuesta completa.
    const trozo = 800;
    if (linea.length <= trozo) {
      debugPrint(linea);
      return;
    }
    for (var i = 0; i < linea.length; i += trozo) {
      final fin = i + trozo < linea.length ? i + trozo : linea.length;
      debugPrint('${i == 0 ? '' : '[API]~ '}${linea.substring(i, fin)}');
    }
  }

  /// Mensaje de error del cuerpo: `mensaje` o el primero de `messages`
  /// (formato de error de ApiTaller: `{"isSuccess": false, "messages": [...]}`).
  static String? _mensajeServidor(dynamic data) {
    if (data is! Map) return null;
    final m = data['mensaje'];
    if (m != null) return m.toString();
    final ms = data['messages'];
    return ms is List && ms.isNotEmpty ? ms.first.toString() : null;
  }
}
