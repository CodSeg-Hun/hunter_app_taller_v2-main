/// País (subsidiaria) con el que opera el usuario. Se elige en el login y se
/// envía a `LoginTaller` como `subsidiaria`.
class Subsidiaria {
  const Subsidiaria({
    required this.codigo,
    required this.nombre,
    required this.bandera,
  });

  /// Id de la subsidiaria en el backend. Vacío = aún no definido.
  final String codigo;
  final String nombre;

  /// Bandera como emoji (no requiere imágenes).
  final String bandera;

  bool get habilitada => codigo.isNotEmpty;

  static const ecuador = Subsidiaria(
    codigo: '2',
    nombre: 'Ecuador',
    bandera: '🇪🇨',
  );
  static const colombia = Subsidiaria(
    codigo: '4',
    nombre: 'Colombia',
    bandera: '🇨🇴',
  );
  static const peru = Subsidiaria(codigo: '3', nombre: 'Perú', bandera: '🇵🇪');
  static const chile = Subsidiaria(
    codigo: '5',
    nombre: 'Chile',
    bandera: '🇨🇱',
  );

  static const todas = [ecuador, colombia, peru, chile];
}
