import 'api_client.dart';
import 'json_campos.dart';
import 'token_servicio.dart';

/// Acceso autenticado a ApiTaller: arma la URL, agrega el token de
/// [tokens] y, si el servidor responde 401, renueva el token y reintenta UNA
/// sola vez (para no entrar en un bucle si las credenciales dejan de servir).
///
/// Se comparte entre el login y los repositorios (ver [Repositories.apiTaller]).
class ApiTaller {
  ApiTaller({
    required String baseUrl,
    required String usuarioApi,
    required String claveApi,
    required ApiClient api,
    DateTime Function()? clock,
  }) : _baseUrl = baseUrl.endsWith('/')
           ? baseUrl.substring(0, baseUrl.length - 1)
           : baseUrl,
       _api = api {
    tokens = TokenServicio(
      loginUrl: uri('Login'),
      usuarioApi: usuarioApi,
      claveApi: claveApi,
      api: api,
      clock: clock,
    );
  }

  final String _baseUrl;
  final ApiClient _api;

  /// Token de servicio en caché.
  late final TokenServicio tokens;

  Uri uri(String path, [Map<String, String>? query]) => Uri.parse(
    '$_baseUrl/$path',
  ).replace(queryParameters: query?.isEmpty ?? true ? null : query);

  /// `GET <base>/<path>?<query>` con Bearer. Devuelve el JSON ya decodificado
  /// (también si el servidor lo envía como string). Lanza [ApiException].
  /// [timeout] reemplaza al de 15 s.
  Future<dynamic> get(
    String path,
    Map<String, String> query, {
    Duration? timeout,
  }) {
    final url = uri(path, query);
    return _conToken((t) => _api.get(url, token: t, timeout: timeout));
  }

  /// `POST <base>/<path>` con [body] en JSON y Bearer. Mismo manejo del token
  /// y de la respuesta que [get]. [timeout] reemplaza al de 15 s;
  /// [usarBreaker] en `false` deja la llamada fuera del circuit breaker.
  Future<dynamic> post(
    String path,
    Object body, {
    Duration? timeout,
    bool usarBreaker = true,
  }) {
    final url = uri(path);
    return _conToken(
      (t) => _api.post(
        url,
        body,
        token: t,
        timeout: timeout,
        usarBreaker: usarBreaker,
      ),
    );
  }

  Future<dynamic> _conToken(
    Future<dynamic> Function(String token) llamar,
  ) async {
    final token = await tokens.obtener();
    try {
      return decodificarJson(await llamar(token));
    } on ApiException catch (e) {
      if (e.statusCode != 401) rethrow;
      tokens.invalidar(token);
      return decodificarJson(await llamar(await tokens.obtener()));
    }
  }
}
