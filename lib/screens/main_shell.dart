import 'package:flutter/material.dart';

import '../models/session_models.dart';
import '../repositories/app_repositories.dart';
import 'app_sections.dart';
import 'login_screen.dart';

/// Contenedor tras el login: [AppBar] con cierre de sesión, barra de etapas y
/// cuerpo en un [IndexedStack]. Las etapas son las pantallas que autoriza la
/// [session]; con una sola se oculta la barra inferior.
class MainShell extends StatefulWidget {
  const MainShell({super.key, required this.session, this.initialIndex = 0});

  final UserSession session;
  final int initialIndex;

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  late final List<AppSection> _sections = [
    for (final s in AppSections.forIds(widget.session.pantallas)) ...[
      s,
      // Oculta: Chequeo original con datos de ejemplo. Para volver a verla,
      // descomentar la línea siguiente.
      // if (s.id == 'chequeo') AppSections.chequeoOriginal,
    ],
  ];
  late int _index = widget.initialIndex.clamp(0, _sections.length - 1);

  Future<void> _logout() async {
    final s = widget.session;
    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Cerrar sesión'),
        content: Text(
          '¿Deseas cerrar la sesión de ${s.nombre}'
          '${s.rol.isEmpty ? '' : ' (${s.rol})'}?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Cerrar sesión'),
          ),
        ],
      ),
    );
    if (confirm != true || !mounted) return;
    Repositories.cerrarSesion();
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_sections[_index].title),
        actions: [
          IconButton(
            onPressed: _logout,
            icon: const Icon(Icons.logout),
            tooltip: 'Cerrar sesión',
          ),
        ],
      ),
      body: IndexedStack(
        index: _index,
        children: [for (final s in _sections) s.child],
      ),
      // NavigationBar exige al menos 2 destinos.
      bottomNavigationBar: _sections.length < 2
          ? null
          : NavigationBar(
              selectedIndex: _index,
              onDestinationSelected: (i) => setState(() => _index = i),
              destinations: [
                for (final s in _sections)
                  NavigationDestination(
                    icon: Icon(s.icon),
                    selectedIcon: Icon(s.selectedIcon),
                    label: s.label,
                  ),
              ],
            ),
    );
  }
}
