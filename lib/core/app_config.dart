/// Configuración de entorno, inyectada al compilar con
/// `--dart-define-from-file=config/desa.json` (no se versiona; ver
/// `config/desa.example.json`). El rol y las pantallas llegan en el login.
///
/// Todo valor inyectado queda dentro del APK y puede extraerse: las
/// credenciales de servicio solo son aceptables en desarrollo.
class AppConfig {
  AppConfig._();

  /// URL base de ApiTaller. Vacía = usuarios de ejemplo (sin backend).
  static const apiBaseUrl = String.fromEnvironment('API_BASE_URL');

  /// Credenciales de servicio para `POST /Login` (obtener el token).
  static const apiUsuario = String.fromEnvironment('API_USUARIO');
  static const apiClave = String.fromEnvironment('API_CLAVE');

  /// `true` muestra el JSON a enviar y la respuesta del servidor; `false` o
  /// sin la clave es la versión del usuario final, sin esas ventanas. Las
  /// pruebas lo cambian.
  static bool modoDebug = const bool.fromEnvironment('MODO_DEBUG');

  /// En [modoDebug] el `email` y el `correo` de la recepción van aquí y no al
  /// cliente.
  static const correoDebug = 'daristega@carsegsa.com';
}
