import '../models/session_models.dart';
import '../models/subsidiaria.dart';
import 'auth_repository.dart';

/// Implementación de [AuthRepository] con usuarios de ejemplo. Usa los mismos
/// códigos de rol que `LoginTaller` y el mismo [RolePermissions], para que la
/// app recorra el mismo camino que con el backend.
class MockAuthRepository implements AuthRepository {
  const MockAuthRepository();

  /// Retardo que imita una respuesta de red.
  static const Duration _latency = Duration(milliseconds: 400);

  static const _usuarios =
      <String, ({String clave, String nombre, String rol})>{
        'admin': (clave: '1234', nombre: 'Administrador', rol: 'S'),
        'tecnico': (clave: '1234', nombre: 'Técnico de taller', rol: 'T'),
        'recepcion': (clave: '1234', nombre: 'Recepcionista', rol: 'R'),
      };

  @override
  Future<UserSession> login(
    String usuario,
    String clave,
    Subsidiaria subsidiaria,
  ) async {
    await Future<void>.delayed(_latency);
    final key = usuario.trim().toLowerCase();
    final u = _usuarios[key];
    if (u == null || u.clave != clave) {
      throw const AuthException('Usuario o contraseña incorrectos');
    }
    return UserSession(
      token: 'mock-token-$key',
      usuario: key,
      nombre: u.nombre,
      rol: u.rol,
      pantallas: RolePermissions.pantallasDe(u.rol)!,
      subsidiaria: subsidiaria,
    );
  }
}
