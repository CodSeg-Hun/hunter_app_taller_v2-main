import 'subsidiaria.dart';

/// Sesión del usuario tras el login (global: `Repositories.session`). Guarda
/// todo lo que devuelve `LoginTaller.respuesta[0]` para las peticiones
/// siguientes ([usuarioId] es el parámetro `usuario`); [dato] lee cualquier
/// campo, aunque no tenga propiedad.
///
/// [pantallas] son las secciones que el usuario puede ver (`AppSections`),
/// derivadas de su código de rol con [RolePermissions].
class UserSession {
  const UserSession({
    required this.token,
    required this.usuario,
    required this.nombre,
    required this.rol,
    required this.pantallas,
    required this.subsidiaria,
    this.usuarioId = '',
    this.taller = '',
    this.codigo = '',
    this.mensaje = '',
    this.convenio = '',
    this.usuarioNet = '',
    this.celular = '',
    this.datos = const {},
  });

  /// Token Bearer obtenido en el login. Las peticiones usan el token en caché
  /// de `Repositories.apiTaller`, que se renueva solo cuando vence.
  final String token;
  final String usuario;
  final String nombre;

  /// Código de rol de `LoginTaller` (S, R, V, T).
  final String rol;
  final List<String> pantallas;
  final String usuarioId;
  final String taller;
  final String codigo;
  final String mensaje;
  final String convenio;
  final String usuarioNet;
  final String celular;

  /// Respuesta completa de `LoginTaller.respuesta[0]`, tal como llegó.
  final Map<String, String> datos;

  /// Subsidiaria elegida en el login; va en las llamadas siguientes.
  final Subsidiaria subsidiaria;

  /// Supervisor (`S` / `V`): en Chequeo puede ver las O/T de otros técnicos;
  /// el técnico (`T`) solo las suyas.
  bool get esSupervisor => rol == 'S' || rol == 'V';

  /// Campo de [datos] sin distinguir mayúsculas ('' si no existe).
  String dato(String campo) {
    final k = campo.toLowerCase();
    for (final e in datos.entries) {
      if (e.key.toLowerCase() == k) return e.value;
    }
    return '';
  }
}

/// Pantallas permitidas por código de rol de `LoginTaller`. `turno` aún no
/// existe en la app: se ignora hasta definir a qué pantalla corresponde.
class RolePermissions {
  RolePermissions._();

  static const _todas = [
    'recepcion',
    'turno',
    'asignacion',
    'chequeo',
    'calidad',
    'salida',
  ];

  static const mapa = <String, List<String>>{
    'S': _todas, // Supervisor
    'V': _todas, // Supervisor / Técnico / Recepción
    'R': ['recepcion', 'turno'], // Receptor
    'T': ['recepcion', 'turno', 'chequeo'], // Técnico / Recepción
  };

  /// Pantallas del rol, o `null` si el código no es conocido.
  static List<String>? pantallasDe(String codigo) =>
      mapa[codigo.trim().toUpperCase()];
}

/// Error de autenticación con un mensaje listo para mostrar al usuario.
class AuthException implements Exception {
  const AuthException(this.message);

  final String message;

  @override
  String toString() => message;
}
