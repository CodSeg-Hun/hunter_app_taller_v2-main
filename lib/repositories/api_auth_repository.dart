import 'package:flutter/foundation.dart';

import '../models/session_models.dart';
import '../models/subsidiaria.dart';
import 'api_client.dart';
import 'api_taller.dart';
import 'auth_repository.dart';
import 'json_campos.dart';
import 'token_servicio.dart';

/// Implementación de [AuthRepository] contra ApiTaller, en 2 pasos:
///
/// 1. `POST /Login` con las credenciales de servicio → `Token` (en caché, ver
///    [TokenServicio]).
/// 2. `GET /LoginTaller` con `Bearer Token` y las credenciales del usuario →
///    datos y código de rol, que quedan completos en la sesión.
class ApiAuthRepository implements AuthRepository {
  ApiAuthRepository({
    required String baseUrl,
    required String usuarioApi,
    required String claveApi,
    ApiClient? api,
    ApiTaller? apiTaller,
  }) : _taller =
           apiTaller ??
           ApiTaller(
             baseUrl: baseUrl,
             usuarioApi: usuarioApi,
             claveApi: claveApi,
             api: api ?? ApiClient(),
           );

  final ApiTaller _taller;

  static const _errorCredenciales = 'Usuario o contraseña incorrectos';

  @override
  Future<UserSession> login(
    String usuario,
    String clave,
    Subsidiaria subsidiaria,
  ) async {
    if (!subsidiaria.habilitada) {
      throw AuthException(
        'La subsidiaria ${subsidiaria.nombre} aún no está habilitada.',
      );
    }

    final dynamic data;
    try {
      data = await _taller.get('LoginTaller', {
        'usuario': usuario.trim(),
        'password': clave,
        'subsidiaria': subsidiaria.codigo,
      });
    } on ApiException catch (e) {
      // 401/403 tras renovar el token: falla la autenticación del servicio.
      if (e.statusCode == 401 || e.statusCode == 403) {
        throw const AuthException(TokenServicio.errorServicio);
      }
      throw AuthException(e.message);
    }

    final lista = campo(data, 'respuesta');
    final dto = lista is List && lista.isNotEmpty && lista.first is Map
        ? lista.first as Map
        : null;
    if (dto == null) throw const AuthException(_errorCredenciales);

    // Respuesta real de Desa: codigo "1" + mensaje "CORRECTO" = válido;
    // codigo "-1" + mensaje "USUARIO INCORRECTO" (super "N") = inválido.
    if (texto(dto, 'Codigo') != '1') {
      final mensaje = texto(dto, 'Mensaje');
      throw AuthException(mensaje.isEmpty ? _errorCredenciales : mensaje);
    }
    final rol = texto(dto, 'Super').toUpperCase();
    final pantallas = RolePermissions.pantallasDe(rol);
    if (pantallas == null) {
      throw const AuthException(
        'Tu usuario no tiene un rol válido para la app',
      );
    }

    final nombre = texto(dto, 'Nombre');
    return UserSession(
      token: await _taller.tokens.obtener(),
      usuario: usuario.trim(),
      nombre: nombre.isEmpty ? usuario.trim() : nombre,
      rol: rol,
      pantallas: pantallas,
      usuarioId: _entero(texto(dto, 'UsuarioId')),
      taller: _entero(texto(dto, 'Taller')),
      codigo: texto(dto, 'Codigo'),
      mensaje: texto(dto, 'Mensaje'),
      convenio: texto(dto, 'Convenio'),
      usuarioNet: _entero(texto(dto, 'UsuarioNet')),
      celular: texto(dto, 'Celular'),
      datos: {
        for (final e in dto.entries)
          e.key.toString(): e.value?.toString().trim() ?? '',
      },
      subsidiaria: subsidiaria,
    );
  }

  /// Paso 1: token del API con las credenciales de servicio (en caché).
  @visibleForTesting
  Future<String> tokenServicio() async {
    try {
      return await _taller.tokens.obtener();
    } on ApiException catch (e) {
      throw AuthException(e.message);
    }
  }

  /// Desa a veces envía los ids como `"1161.0"`; las peticiones esperan
  /// `"1161"`.
  static String _entero(String v) => v.replaceFirst(RegExp(r'\.0+$'), '');
}
