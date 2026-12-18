import 'dart:convert';

/// Utilidades para leer las respuestas de ApiTaller.

/// Algunos endpoints de .NET devuelven el JSON serializado como string. Si
/// el texto no es JSON, se devuelve tal cual (respuestas `text/plain`).
dynamic decodificarJson(dynamic data) {
  if (data is! String) return data;
  try {
    return jsonDecode(data);
  } on FormatException {
    return data;
  }
}

/// Lee un campo sin distinguir mayúsculas (`Token` / `token`).
dynamic campo(dynamic m, String key) {
  if (m is! Map) return null;
  final k = key.toLowerCase();
  for (final e in m.entries) {
    if (e.key.toString().toLowerCase() == k) return e.value;
  }
  return null;
}

/// Campo como texto sin espacios ('' si falta o es null).
String texto(dynamic m, String key) => campo(m, key)?.toString().trim() ?? '';
