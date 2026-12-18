import 'package:geolocator/geolocator.dart';

/// Latitud y longitud como texto, igual que Android (`String.valueOf`).
typedef Coordenadas = ({String latitud, String longitud});

/// No se pudo leer el GPS; [message] está listo para mostrar.
class UbicacionException implements Exception {
  const UbicacionException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Lee la ubicación del equipo: pide el permiso si hace falta y lanza
/// [UbicacionException] si el GPS está apagado, se negó el permiso o no
/// respondió a tiempo.
Future<Coordenadas> ubicacionActual({
  Duration limite = const Duration(seconds: 15),
}) async {
  try {
    return await _leer(limite);
  } on UbicacionException {
    rethrow;
  } on Exception {
    // Errores del plugin (p. ej. MissingPluginException en web o pruebas):
    // un aviso, no un fallo que deje la pantalla trabada.
    throw const UbicacionException('No se pudo leer el GPS del equipo.');
  }
}

Future<Coordenadas> _leer(Duration limite) async {
  if (!await Geolocator.isLocationServiceEnabled()) {
    throw const UbicacionException(
      'El GPS está apagado. Actívalo para registrar la ubicación.',
    );
  }
  var permiso = await Geolocator.checkPermission();
  if (permiso == LocationPermission.denied) {
    permiso = await Geolocator.requestPermission();
  }
  if (permiso == LocationPermission.denied) {
    throw const UbicacionException(
      'Sin permiso de ubicación: no se puede registrar dónde se hizo el '
      'chequeo.',
    );
  }
  if (permiso == LocationPermission.deniedForever) {
    throw const UbicacionException(
      'El permiso de ubicación está bloqueado. Habilítalo en los ajustes de '
      'la app.',
    );
  }
  try {
    final p = await Geolocator.getCurrentPosition(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.high,
        timeLimit: limite,
      ),
    );
    return (latitud: '${p.latitude}', longitud: '${p.longitude}');
  } on Exception {
    throw const UbicacionException(
      'No se pudo obtener la ubicación. Intenta de nuevo al aire libre.',
    );
  }
}
