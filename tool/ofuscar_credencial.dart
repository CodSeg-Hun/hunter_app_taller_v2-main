// Reemplaza API_USUARIO y API_CLAVE (texto plano) de un archivo de config por
// API_CREDENCIAL ofuscada (ver lib/core/credencial_servicio.dart), para que no
// queden en texto plano dentro del APK.
//
//   dart run tool/ofuscar_credencial.dart config/desa.json
//
// Para cambiar las credenciales: volver a poner API_USUARIO y API_CLAVE en
// texto plano en el archivo y ejecutar de nuevo.
import 'dart:convert';
import 'dart:io';

import 'package:hunter_demo/core/credencial_servicio.dart';

void main(List<String> args) {
  final ruta = args.isEmpty ? 'config/desa.json' : args.first;
  final archivo = File(ruta);
  if (!archivo.existsSync()) {
    stderr.writeln('No existe $ruta.');
    exitCode = 1;
    return;
  }

  final config = jsonDecode(archivo.readAsStringSync()) as Map<String, dynamic>;
  final usuario = '${config['API_USUARIO'] ?? ''}';
  final clave = '${config['API_CLAVE'] ?? ''}';
  if (usuario.isEmpty || clave.isEmpty) {
    stderr.writeln(
      config.containsKey('API_CREDENCIAL')
          ? '$ruta ya tiene API_CREDENCIAL. Para cambiarla, pon API_USUARIO y '
                'API_CLAVE en texto plano y vuelve a ejecutar.'
          : 'Pon API_USUARIO y API_CLAVE en texto plano en $ruta y vuelve a '
                'ejecutar.',
    );
    exitCode = 1;
    return;
  }

  final ofuscada = CredencialServicio(usuario, clave).ofuscar();
  final leida = CredencialServicio.leer(ofuscada);
  if (leida?.usuario != usuario || leida?.clave != clave) {
    stderr.writeln(
      'No se pudo verificar la credencial ofuscada; $ruta no cambió.',
    );
    exitCode = 1;
    return;
  }

  config
    ..remove('API_USUARIO')
    ..remove('API_CLAVE')
    ..['API_CREDENCIAL'] = ofuscada;
  archivo.writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(config)}\n',
  );
  stdout.writeln(
    '$ruta: API_USUARIO y API_CLAVE reemplazadas por API_CREDENCIAL.',
  );
}
