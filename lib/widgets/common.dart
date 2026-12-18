import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import '../theme/app_theme.dart';

/// Píldora de estado con fondo tenue: variante semántica ([kind]) o un color
/// de acento ([StatusPill.tint]).
class StatusPill extends StatelessWidget {
  const StatusPill(this.label, {super.key, this.kind = PillKind.neutral})
      : _tint = null;

  /// Píldora suave derivada de un color arbitrario (p. ej. fase de Salida).
  const StatusPill.tint(this.label, {super.key, required Color color})
      : _tint = color,
        kind = PillKind.neutral;

  final String label;
  final PillKind kind;
  final Color? _tint;

  @override
  Widget build(BuildContext context) {
    final Color bg, fg, border;
    if (_tint != null) {
      bg = _tint.withValues(alpha: 0.12);
      fg = _tint;
      border = _tint.withValues(alpha: 0.35);
    } else {
      final s = AppColors.semantic(kind);
      bg = s.bg;
      fg = s.fg;
      border = s.border;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: border),
      ),
      child: Text(
        label.toUpperCase(),
        style: TextStyle(
          color: fg,
          fontSize: 10,
          fontWeight: FontWeight.w700,
          letterSpacing: 0.3,
        ),
      ),
    );
  }
}

/// Barra de sub-pestañas; la activa lleva borde inferior y texto en primary.
class SubTabBar extends StatelessWidget {
  const SubTabBar({
    super.key,
    required this.labels,
    required this.activeIndex,
    required this.onTap,
  });

  final List<String> labels;
  final int activeIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      child: Row(
        children: [
          for (var i = 0; i < labels.length; i++)
            Expanded(
              child: InkWell(
                onTap: () => onTap(i),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(
                        color: i == activeIndex
                            ? AppColors.primary
                            : AppColors.border,
                        width: i == activeIndex ? 2.5 : 1,
                      ),
                    ),
                  ),
                  child: Text(
                    labels[i],
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: i == activeIndex
                          ? AppColors.primary
                          : AppColors.textMuted,
                      fontWeight:
                          i == activeIndex ? FontWeight.w600 : FontWeight.w500,
                      fontSize: 13,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Título de sección en negrita con ícono opcional.
class SectionHeader extends StatelessWidget {
  const SectionHeader(this.title, {super.key, this.trailing, this.icon});

  final String title;
  final Widget? trailing;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 14, 10, 8),
      child: Row(
        children: [
          if (icon != null) ...[
            Icon(icon, size: 18, color: AppColors.primary),
            const SizedBox(width: 8),
          ],
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                color: AppColors.textStrong,
                fontWeight: FontWeight.w700,
                fontSize: 14.5,
              ),
            ),
          ),
          ?trailing,
        ],
      ),
    );
  }
}

/// Fila etiqueta + valor de solo lectura.
class ReadOnlyField extends StatelessWidget {
  const ReadOnlyField({
    super.key,
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
                color: highlight ? AppColors.editable : Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Campo editable con etiqueta; usa el borde por defecto del tema.
class EditableField extends StatelessWidget {
  const EditableField({
    super.key,
    required this.label,
    required this.initialValue,
    required this.onChanged,
    this.keyboardType,
    this.hint,
    this.labelWidth = 140,
    this.maxLength = 50,
  });

  final String label;
  final String initialValue;
  final ValueChanged<String> onChanged;
  final TextInputType? keyboardType;
  final String? hint;
  final double labelWidth;

  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 10),
            child: SizedBox(
              width: labelWidth,
              child: Text(
                label,
                style: const TextStyle(color: Colors.black54, fontSize: 13),
              ),
            ),
          ),
          Expanded(
            child: TextFormField(
              initialValue: initialValue,
              keyboardType: keyboardType,
              onChanged: onChanged,
              maxLength: maxLength,
              style: const TextStyle(fontSize: 13),
              decoration: InputDecoration(
                hintText: hint,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Campo que abre un selector (fecha, hora…) al tocarlo; no admite texto libre.
class PickerField extends StatelessWidget {
  const PickerField({
    super.key,
    required this.label,
    required this.value,
    required this.onTap,
    this.hint,
    this.icon,
    this.labelWidth = 140,
  });

  final String label;
  final String value;
  final VoidCallback onTap;
  final String? hint;
  final IconData? icon;
  final double labelWidth;

  @override
  Widget build(BuildContext context) {
    final hasValue = value.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: labelWidth,
            child: Text(
              label,
              style: const TextStyle(color: Colors.black54, fontSize: 13),
            ),
          ),
          Expanded(
            child: InkWell(
              onTap: onTap,
              child: InputDecorator(
                decoration: InputDecoration(
                  suffixIcon: Icon(icon, size: 20, color: Colors.black54),
                ),
                child: Text(
                  hasValue ? value : (hint ?? ''),
                  style: TextStyle(
                    fontSize: 13,
                    color: hasValue ? Colors.black87 : Colors.black38,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Campo de filtro: etiqueta azul arriba y el input debajo.
class FilterField extends StatelessWidget {
  const FilterField({
    super.key,
    required this.label,
    required this.controller,
    this.hint,
    this.onSubmit,
    this.keyboardType,
    this.numeric = false,
    this.maxLength = 50,
  });

  final String label;
  final TextEditingController controller;
  final String? hint;
  final VoidCallback? onSubmit;
  final TextInputType? keyboardType;

  /// Solo admite dígitos (p. ej. Orden Servicio).
  final bool numeric;

  final int? maxLength;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FilterLabel(label),
        const SizedBox(height: 4),
        TextField(
          controller: controller,
          keyboardType:
              numeric ? TextInputType.number : keyboardType,
          inputFormatters:
              numeric ? [FilteringTextInputFormatter.digitsOnly] : null,
          maxLength: maxLength,
          textInputAction:
              onSubmit != null ? TextInputAction.search : TextInputAction.next,
          onSubmitted: onSubmit != null ? (_) => onSubmit!() : null,
          decoration: InputDecoration(
            hintText: hint ?? label,
            filled: true,
            fillColor: Colors.white,
          ),
        ),
      ],
    );
  }
}

final DateFormat kFilterDateFmt = DateFormat('dd/MM/yyyy');

/// Texto de un filtro de fecha a [DateTime], o null si no es válido.
DateTime? parseFilterDate(String text) {
  final t = text.trim();
  if (t.isEmpty) return null;
  try {
    return kFilterDateFmt.parseStrict(t);
  } catch (_) {
    return null;
  }
}

/// Filtro de fecha con el estilo de [FilterField]: abre un selector y muestra
/// `dd/MM/yyyy`; no admite texto libre.
class FilterDateField extends StatelessWidget {
  const FilterDateField({
    super.key,
    required this.label,
    required this.controller,
    this.firstDate,
    this.lastDate,
    this.onChanged,
    this.enabled = true,
  });

  final String label;
  final TextEditingController controller;
  final DateTime? firstDate;
  final DateTime? lastDate;

  /// Se llama al elegir una fecha nueva, para volver a consultar.
  final ValueChanged<DateTime>? onChanged;

  /// En false se ve gris y no abre el selector (p. ej. la fecha final cuando
  /// el filtro es de un solo día).
  final bool enabled;

  static final DateFormat _fmt = kFilterDateFmt;

  Future<void> _pick(BuildContext context) async {
    final fd = firstDate ?? DateTime(2020);
    final ld = lastDate ?? DateTime(2035);
    DateTime initial = DateTime.now();
    final txt = controller.text.trim();
    if (txt.isNotEmpty) {
      try {
        initial = _fmt.parseStrict(txt);
      } catch (_) {}
    }
    // showDatePicker falla si la fecha inicial está fuera del rango.
    if (initial.isBefore(fd)) initial = fd;
    if (initial.isAfter(ld)) initial = ld;
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: fd,
      lastDate: ld,
      helpText: label,
    );
    if (picked != null) {
      controller.text = _fmt.format(picked);
      onChanged?.call(picked);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _FilterLabel(label),
        const SizedBox(height: 4),
        InkWell(
          onTap: enabled ? () => _pick(context) : null,
          child: InputDecorator(
            decoration: InputDecoration(
              filled: true,
              fillColor: enabled ? Colors.white : const Color(0xFFF1F3F5),
              suffixIcon: Icon(
                enabled ? Icons.calendar_today : Icons.lock_outline,
                size: 18,
                color: AppColors.textMuted,
              ),
            ),
            // Escucha el controller para mostrar la fecha elegida aunque la
            // pantalla no llame a setState.
            child: ListenableBuilder(
              listenable: controller,
              builder: (context, _) {
                final hasValue = controller.text.trim().isNotEmpty;
                return Text(
                  hasValue ? controller.text : 'dd/mm/aaaa',
                  style: TextStyle(
                    fontSize: 14,
                    color: !enabled
                        ? AppColors.textMuted
                        : (hasValue
                            ? AppColors.textStrong
                            : AppColors.iconMuted),
                  ),
                );
              },
            ),
          ),
        ),
      ],
    );
  }
}

/// Etiqueta azul reutilizada por los campos de filtro.
class _FilterLabel extends StatelessWidget {
  const _FilterLabel(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(
      text,
      style: const TextStyle(
        color: AppColors.label,
        fontWeight: FontWeight.w700,
        fontSize: 12,
      ),
    );
  }
}

/// Dropdown de filtro con etiqueta azul arriba, mismo estilo que [FilterField].
class FilterDropdown<T> extends StatelessWidget {
  const FilterDropdown({
    super.key,
    required this.label,
    required this.value,
    required this.items,
    required this.itemLabel,
    required this.onChanged,
  });

  final String label;
  final T value;
  final List<T> items;
  final String Function(T) itemLabel;

  /// `null` bloquea el combo (p. ej. el técnico en Chequeo).
  final ValueChanged<T?>? onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppColors.label,
            fontWeight: FontWeight.w700,
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 4),
        DropdownButtonFormField<T>(
          initialValue: value,
          isExpanded: true,
          style: const TextStyle(fontSize: 13, color: Colors.black87),
          decoration: const InputDecoration(filled: true, fillColor: Colors.white),
          items: [
            for (final item in items)
              DropdownMenuItem<T>(
                value: item,
                child: Text(itemLabel(item), overflow: TextOverflow.ellipsis),
              ),
          ],
          onChanged: onChanged,
        ),
      ],
    );
  }
}

class SearchIconButton extends StatelessWidget {
  const SearchIconButton({super.key, required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.steel,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onPressed,
        customBorder: const CircleBorder(),
        child: const Padding(
          padding: EdgeInsets.all(10),
          child: Icon(Icons.search, color: Colors.white, size: 22),
        ),
      ),
    );
  }
}

/// Aviso ("Grabando…") que bloquea la pantalla mientras se envía algo al
/// servidor; va como último hijo de un [Stack]. [avance] (0…1) llena la barra
/// (`null` = en movimiento); [listo] la cambia por un check verde.
class AvisoProcesando extends StatelessWidget {
  const AvisoProcesando(
    this.titulo, {
    super.key,
    this.detalle,
    this.avance,
    this.listo = false,
  });

  final String titulo;
  final String? detalle;
  final double? avance;
  final bool listo;

  @override
  Widget build(BuildContext context) {
    final detalle = this.detalle;
    return Positioned.fill(
      child: ColoredBox(
        color: Colors.black26,
        child: Center(
          child: Card(
            margin: const EdgeInsets.all(24),
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: SizedBox(
                width: 300,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (listo) ...[
                      const Icon(
                        Icons.check_circle,
                        color: AppColors.accent,
                        size: 48,
                      ),
                      const SizedBox(height: 10),
                    ],
                    Text(
                      titulo,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 16,
                      ),
                    ),
                    if (detalle != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        detalle,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: Colors.black54),
                      ),
                    ],
                    if (!listo) ...[
                      const SizedBox(height: 14),
                      LinearProgressIndicator(
                        value: avance,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
