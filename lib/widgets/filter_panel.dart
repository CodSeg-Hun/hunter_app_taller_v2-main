import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// Panel de filtros que arranca contraído y muestra los filtros activos en
/// chips; expandido, reparte los [fields] en columnas según el ancho.
class FilterPanel extends StatefulWidget {
  const FilterPanel({
    super.key,
    required this.fields,
    required this.onSearch,
    this.onClear,
    this.activeChips = const [],
    this.extra,
    this.minFieldWidth = 220,
    this.searchEnabled = true,
  });

  final List<Widget> fields;
  final VoidCallback onSearch;
  final VoidCallback? onClear;

  /// Filtros aplicados que se ven con el panel contraído.
  final List<String> activeChips;

  /// Fila opcional bajo *Buscar* (checkbox, acción de selección, leyenda…).
  final Widget? extra;

  final double minFieldWidth;

  /// `false` deshabilita *Buscar* (p. ej. mientras no haya ningún criterio).
  final bool searchEnabled;

  @override
  State<FilterPanel> createState() => _FilterPanelState();
}

class _FilterPanelState extends State<FilterPanel>
    with WidgetsBindingObserver {
  bool _expanded = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  /// Recalcula el alto máximo al abrir o cerrar el teclado o al girar:
  /// View.of no avisa de esos cambios por sí solo.
  @override
  void didChangeMetrics() {
    if (mounted && _expanded) setState(() {});
  }

  void _toggle() {
    setState(() => _expanded = !_expanded);
  }

  void _search() {
    widget.onSearch();
    // Se contrae al buscar para dejar ver los resultados.
    if (_expanded) {
      setState(() => _expanded = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final expanded = _expanded;
    // Con el teclado abierto el panel expandido desbordaba: se limita a parte
    // del alto visible y se desplaza. Se mide con View porque el Scaffold
    // quita el teclado del MediaQuery de su body.
    final vista = View.of(context);
    final dpr = vista.devicePixelRatio;
    final visible = (vista.physicalSize.height -
            vista.viewInsets.bottom -
            vista.padding.top) /
        dpr;
    final altoMax = ((visible - kToolbarHeight) * 0.75).clamp(120.0, 2000.0);
    return Material(
      color: AppColors.sectionBg,
      child: AnimatedSize(
        duration: const Duration(milliseconds: 180),
        alignment: Alignment.topCenter,
        curve: Curves.easeOut,
        child: expanded
            ? ConstrainedBox(
                constraints: BoxConstraints(maxHeight: altoMax),
                child: SingleChildScrollView(child: _buildExpanded()),
              )
            : _buildCollapsed(),
      ),
    );
  }

  Widget _buildCollapsed() {
    final chips = widget.activeChips;
    return InkWell(
      onTap: _toggle,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            const Icon(Icons.tune, size: 20, color: AppColors.slate),
            const SizedBox(width: 8),
            Expanded(
              child: chips.isEmpty
                  ? const Text(
                      'Filtros',
                      style: TextStyle(
                        color: Colors.black54,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  : SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final c in chips)
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: _Chip(c),
                            ),
                        ],
                      ),
                    ),
            ),
            const SizedBox(width: 6),
            _toggleButton(),
          ],
        ),
      ),
    );
  }

  /// Mismo botón y posición en ambos estados; solo cambia el chevron.
  Widget _toggleButton() {
    final expanded = _expanded;
    return IconButton(
      tooltip: expanded ? 'Ocultar filtros' : 'Mostrar filtros',
      visualDensity: VisualDensity.compact,
      icon: Icon(
        expanded ? Icons.expand_less : Icons.expand_more,
        color: AppColors.slate,
      ),
      onPressed: _toggle,
    );
  }

  Widget _buildExpanded() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 8, 12, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Icon(Icons.tune, size: 18, color: AppColors.slate),
              const SizedBox(width: 6),
              const Text(
                'Filtros',
                style: TextStyle(
                  color: AppColors.slate,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              _toggleButton(),
            ],
          ),
          const SizedBox(height: 4),
          _ResponsiveFields(
            minFieldWidth: widget.minFieldWidth,
            fields: widget.fields,
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              if (widget.onClear != null) ...[
                OutlinedButton.icon(
                  onPressed: widget.onClear,
                  icon: const Icon(Icons.clear, size: 18),
                  label: const Text('Limpiar'),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: widget.searchEnabled ? _search : null,
                  icon: const Icon(Icons.search),
                  label: const Text('Buscar'),
                ),
              ),
            ],
          ),
          if (widget.extra != null) ...[
            const SizedBox(height: 4),
            widget.extra!,
          ],
        ],
      ),
    );
  }
}

class _ResponsiveFields extends StatelessWidget {
  const _ResponsiveFields({required this.fields, required this.minFieldWidth});

  final List<Widget> fields;
  final double minFieldWidth;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final maxW = constraints.maxWidth;
        final cols = (maxW / minFieldWidth).floor().clamp(1, fields.length);
        if (cols <= 1) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < fields.length; i++) ...[
                if (i > 0) const SizedBox(height: 8),
                fields[i],
              ],
            ],
          );
        }
        const spacing = 10.0;
        final itemW = (maxW - spacing * (cols - 1)) / cols;
        return Wrap(
          spacing: spacing,
          runSpacing: 8,
          children: [
            for (final f in fields) SizedBox(width: itemW, child: f),
          ],
        );
      },
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip(this.label);
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: const TextStyle(
            fontSize: 11.5,
            color: AppColors.primary,
            fontWeight: FontWeight.w600),
      ),
    );
  }
}
