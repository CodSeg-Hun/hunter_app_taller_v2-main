import 'package:flutter/material.dart';

import 'asignacion/asignacion_screen.dart';
import 'chequeo/chequeo_screen.dart';
import 'chequeo_original/chequeo_screen.dart' as original;
import 'control_calidad/control_calidad_screen.dart';
import 'reception/reception_search_screen.dart';
import 'salida/salida_screen.dart';

/// Una sección navegable del [MainShell].
class AppSection {
  const AppSection({
    required this.id,
    required this.title,
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.child,
  });

  /// Identificador que envía el backend en `pantallas`.
  final String id;
  final String title;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget child;
}

/// Catálogo de pantallas que la app sabe mostrar. El backend decide cuáles ve
/// cada usuario; aquí solo se define cómo se dibuja cada una.
class AppSections {
  AppSections._();

  static const all = <AppSection>[
    AppSection(
      id: 'recepcion',
      title: 'Recepción de Vehículos',
      label: 'Recepción',
      icon: Icons.directions_car_outlined,
      selectedIcon: Icons.directions_car,
      child: ReceptionSection(),
    ),
    AppSection(
      id: 'asignacion',
      title: 'Asignación de Técnico',
      label: 'Asignación',
      icon: Icons.person_add_alt_1_outlined,
      selectedIcon: Icons.person_add_alt_1,
      child: AsignacionScreen(),
    ),
    AppSection(
      id: 'chequeo',
      title: 'Chequeo de Órdenes',
      label: 'Chequeos',
      icon: Icons.checklist_outlined,
      selectedIcon: Icons.checklist,
      child: ChequeoScreen(),
    ),
    AppSection(
      id: 'calidad',
      title: 'Control de Calidad',
      label: 'Calidad',
      icon: Icons.verified_user_outlined,
      selectedIcon: Icons.verified_user,
      child: ControlCalidadScreen(),
    ),
    AppSection(
      id: 'salida',
      title: 'Salida de Vehículos',
      label: 'Salida',
      icon: Icons.exit_to_app_outlined,
      selectedIcon: Icons.exit_to_app,
      child: SalidaScreen(),
    ),
  ];

  /// Pantalla original de Chequeo con datos de ejemplo (no llama al API); va
  /// junto a la conectada para quien tiene Chequeo.
  static const chequeoOriginal = AppSection(
    id: 'chequeo-original',
    title: 'Chequeo original (datos de ejemplo)',
    label: 'Original',
    icon: Icons.history_outlined,
    selectedIcon: Icons.history,
    child: original.ChequeoScreen(),
  );

  /// Secciones permitidas, en el orden del flujo del taller. Los ids
  /// desconocidos se ignoran; no importan mayúsculas ni espacios.
  static List<AppSection> forIds(Iterable<String> ids) {
    final allowed = {for (final id in ids) id.trim().toLowerCase()};
    return [
      for (final s in all)
        if (allowed.contains(s.id)) s,
    ];
  }
}
