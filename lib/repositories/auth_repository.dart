import '../models/session_models.dart';
import '../models/subsidiaria.dart';

/// Contrato de autenticación. Implementaciones: [MockAuthRepository] (usuarios
/// de ejemplo) y [ApiAuthRepository] (servicio real por URL).
abstract class AuthRepository {
  /// Valida las credenciales en la [subsidiaria] elegida y devuelve la sesión
  /// con las pantallas permitidas. Lanza [AuthException] si no es válida.
  Future<UserSession> login(
    String usuario,
    String clave,
    Subsidiaria subsidiaria,
  );
}
