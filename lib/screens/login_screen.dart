import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../core/app_config.dart';
import '../models/session_models.dart';
import '../models/subsidiaria.dart';
import '../repositories/app_repositories.dart';
import 'app_sections.dart';
import 'main_shell.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _userController = TextEditingController();
  final _passController = TextEditingController();
  final _passFocus = FocusNode();
  bool _obscurePassword = true;
  bool _cargando = false;
  Subsidiaria _subsidiaria = Subsidiaria.ecuador;
  String? _errorMessage;

  @override
  void dispose() {
    _userController.dispose();
    _passController.dispose();
    _passFocus.dispose();
    super.dispose();
  }

  /// Valida la sesión contra el servicio de login y abre solo las pantallas
  /// que el backend autoriza para el rol del usuario.
  Future<void> _login() async {
    if (_cargando) return;
    final usuario = _userController.text.trim();
    final clave = _passController.text;
    if (usuario.isEmpty || clave.isEmpty) {
      setState(() => _errorMessage = 'Ingresa usuario y contraseña');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {
      _cargando = true;
      _errorMessage = null;
    });

    String? error;
    try {
      final session = await Repositories.auth.login(
        usuario,
        clave,
        _subsidiaria,
      );
      if (!mounted) return;
      if (AppSections.forIds(session.pantallas).isEmpty) {
        error = 'Tu usuario no tiene pantallas asignadas';
      } else {
        Repositories.session = session;
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(builder: (_) => MainShell(session: session)),
        );
        return;
      }
    } on AuthException catch (e) {
      error = e.message;
    }
    if (!mounted) return;
    setState(() {
      _cargando = false;
      _errorMessage = error;
    });
  }

  /// Versión instalada, ambiente y modo de compilación, para saber qué APK
  /// tiene el equipo.
  Future<void> _verVersion() async {
    final info = await PackageInfo.fromPlatform();
    if (!mounted) return;
    // Distingue dos APK con la misma versión (no existe en web).
    final instalada = info.updateTime ?? info.installTime;
    // Fecha de compilación (`--dart-define=COMPILADO=…`): sí existe en web.
    const compilado = String.fromEnvironment('COMPILADO');
    final url = AppConfig.apiBaseUrl;
    final ambiente = url.isEmpty
        ? 'Demo (sin backend)'
        : url.contains('Desa')
            ? 'ApiTaller Desa'
            : 'ApiTaller';
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Versión instalada'),
        content: Text(
          'Versión: ${info.version} (compilación ${info.buildNumber})\n'
          'Ambiente: $ambiente\n'
          'Modo: ${kReleaseMode ? 'release' : 'debug'}'
          '${compilado.isEmpty ? '' : '\nCompilada: $compilado'}'
          '${instalada == null ? '' : '\nInstalada: ${DateFormat('dd/MM/yyyy HH:mm').format(instalada)}'}',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cerrar'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      floatingActionButtonLocation: FloatingActionButtonLocation.endTop,
      floatingActionButton: IconButton(
        tooltip: 'Versión',
        icon: const Icon(Icons.info_outline, color: Colors.black38),
        onPressed: _verVersion,
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Image.asset(
                  'assets/images/logo_hunter.png',
                  width: 200,
                  height: 200,
                  fit: BoxFit.contain,
                ),
                const SizedBox(height: 32),

                TextField(
                  controller: _userController,
                  autofocus: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  keyboardType: TextInputType.text,
                  textInputAction: TextInputAction.next,
                  autofillHints: const [AutofillHints.username],
                  onSubmitted: (_) => _passFocus.requestFocus(),
                  decoration: const InputDecoration(
                    labelText: 'Usuario',
                    prefixIcon: Icon(Icons.person_outline),
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 16),

                TextField(
                  controller: _passController,
                  focusNode: _passFocus,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  autofillHints: const [AutofillHints.password],
                  onSubmitted: (_) => _login(),
                  decoration: InputDecoration(
                    labelText: 'Contraseña',
                    prefixIcon: const Icon(Icons.lock_outline),
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off
                            : Icons.visibility,
                      ),
                      onPressed: () {
                        setState(() => _obscurePassword = !_obscurePassword);
                      },
                    ),
                  ),
                ),
                const SizedBox(height: 16),

                // Subsidiaria (país): se envía a LoginTaller.
                DropdownButtonFormField<Subsidiaria>(
                  initialValue: _subsidiaria,
                  decoration: const InputDecoration(
                    labelText: 'Subsidiaria',
                    prefixIcon: Icon(Icons.public),
                    border: OutlineInputBorder(),
                  ),
                  items: [
                    for (final s in Subsidiaria.todas)
                      DropdownMenuItem(
                        value: s,
                        child: Row(
                          children: [
                            Text(
                              s.bandera,
                              style: const TextStyle(fontSize: 22),
                            ),
                            const SizedBox(width: 12),
                            Text(s.nombre),
                          ],
                        ),
                      ),
                  ],
                  onChanged: _cargando
                      ? null
                      : (s) => setState(() => _subsidiaria = s!),
                ),
                const SizedBox(height: 8),

                if (_errorMessage != null)
                  Text(
                    _errorMessage!,
                    style: const TextStyle(color: Colors.red),
                  ),
                const SizedBox(height: 16),

                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: _cargando ? null : _login,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                    ),
                    child: _cargando
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Text('Iniciar sesión'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
