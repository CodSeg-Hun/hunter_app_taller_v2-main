import 'dart:convert';
import 'dart:typed_data';

/// Imagen capturada/seleccionada con un comentario (caption) opcional.
/// Modelo único compartido por Recepción, Chequeo y Control de Calidad.
class PhotoItem {
  PhotoItem({required this.bytes, this.caption = ''});

  final Uint8List bytes;
  String caption;

  /// Ya subida al servidor (fotos del chequeo): no se vuelve a enviar.
  bool enviada = false;

  /// Base64 de la imagen (lo que se envía al backend). Se calcula una sola
  /// vez: con fotos de varios MB recodificar en cada uso pesaba en la UI.
  late final String base64 = base64Encode(bytes);
}
