import '../models/reception_models.dart';
import 'json_campos.dart';

/// Convierte la respuesta de `GET /ConsultaAccesorio` en [Accessory]. Cada
/// fila trae dos accesorios: `A1`/`A2` y `A3`/`A4` (código y descripción). Se
/// muestra la descripción; el código se conserva para guardar la recepción.
class AccesoriosMapper {
  AccesoriosMapper._();

  static const _pares = [('A1', 'A2'), ('A3', 'A4')];

  static List<Accessory> lista(dynamic data) {
    final results = campo(decodificarJson(data), 'results');
    if (results is! List) return const [];

    final vistos = <String>{};
    final lista = <Accessory>[];
    for (final fila in results) {
      if (fila is! Map) continue;
      for (final (cod, desc) in _pares) {
        final codigo = texto(fila, cod);
        final nombre = texto(fila, desc);
        if (nombre.isEmpty) continue;
        if (codigo.isNotEmpty && !vistos.add(codigo)) continue;
        lista.add(Accessory(nombre, codigo: codigo));
      }
    }
    // El API ordena como texto (A1, A11, A13 … A3): se ordena por el número
    // del código. Los códigos sin número van al final. `sort` de Dart no es
    // estable, por eso se desempata por la posición original.
    final pos = {for (var i = 0; i < lista.length; i++) lista[i]: i};
    lista.sort((a, b) {
      final c = _numero(a.codigo).compareTo(_numero(b.codigo));
      return c != 0 ? c : pos[a]!.compareTo(pos[b]!);
    });
    return lista;
  }

  static int _numero(String codigo) {
    final m = RegExp(r'\d+').firstMatch(codigo);
    return m == null ? 1 << 30 : int.parse(m.group(0)!);
  }
}
