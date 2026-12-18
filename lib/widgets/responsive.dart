import 'package:flutter/material.dart';

/// Cortes de ancho y alto del diseño adaptativo (teléfono y tablet).
class Breakpoints {
  Breakpoints._();

  /// Por debajo de este ancho la pantalla es compacta (una columna).
  static const double compact = 600;

  /// A partir de este ancho se muestran dos columnas de resultados.
  static const double wide = 720;

  /// Ancho máximo de cada tarjeta en el grid de resultados.
  static const double cardMaxExtent = 480;

  /// Por debajo de este alto conviene contraer los filtros (p. ej. teléfono
  /// en horizontal).
  static const double shortHeight = 500;
}

extension ResponsiveContext on BuildContext {
  Size get _size => MediaQuery.sizeOf(this);

  bool get isLandscape => MediaQuery.orientationOf(this) == Orientation.landscape;

  bool get isShortHeight => _size.height < Breakpoints.shortHeight;

  bool get shouldCollapseFilters => isLandscape || isShortHeight;

  bool get isWide => _size.width >= Breakpoints.wide;
}

/// Reparte las tarjetas de resultados en columnas según el ancho: una en
/// pantallas angostas, dos o más en las anchas.
class AutoGrid extends StatelessWidget {
  const AutoGrid({
    super.key,
    required this.children,
    this.maxColumnExtent = Breakpoints.cardMaxExtent,
    this.spacing = 8,
    this.runSpacing = 8,
    this.padding = const EdgeInsets.fromLTRB(12, 10, 12, 12),
  });

  final List<Widget> children;
  final double maxColumnExtent;
  final double spacing;
  final double runSpacing;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: padding,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxW = constraints.maxWidth;
          final cols = (maxW / maxColumnExtent).floor().clamp(1, 4);
          if (cols <= 1) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) SizedBox(height: runSpacing),
                  children[i],
                ],
              ],
            );
          }
          final itemW = (maxW - spacing * (cols - 1)) / cols;
          return Wrap(
            spacing: spacing,
            runSpacing: runSpacing,
            children: [
              for (final child in children)
                SizedBox(width: itemW, child: child),
            ],
          );
        },
      ),
    );
  }
}
