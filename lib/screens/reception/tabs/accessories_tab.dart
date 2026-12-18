import 'package:flutter/material.dart';

import '../../../repositories/app_repositories.dart';
import '../../../state/reception_form.dart';
import '../../../theme/app_theme.dart';
import '../../../widgets/common.dart';

/// Pestaña Accesorios: registra los accesorios con los que cuenta el vehículo,
/// con seleccionar/deseleccionar todo y novedades.
class AccessoriesTab extends StatelessWidget {
  const AccessoriesTab({super.key, required this.form});

  final ReceptionForm form;

  @override
  Widget build(BuildContext context) {
    final allSelected = form.accesorios.every((a) => a.selected);
    final noneSelected = form.accesorios.every((a) => !a.selected);

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          clipBehavior: Clip.antiAlias,
          elevation: 1,
          margin: EdgeInsets.zero,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SectionHeader(
                'Accesorios',
                trailing: Text(
                  '${form.accesoriosSeleccionados}/${form.accesorios.length}',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(14),
                child: TextFormField(
                  initialValue: form.novedadesAccesorios,
                  maxLength: 200,
                  onChanged: (v) =>
                      form.update(() => form.novedadesAccesorios = v),
                  decoration: const InputDecoration(labelText: 'Novedades'),
                ),
              ),
              // Accesorios de `ConsultaAccesorio`: cargando, error con
              // reintento, vacío o la lista.
              if (form.cargandoAccesorios)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (form.errorAccesorios != null)
                _Aviso(
                  icon: Icons.cloud_off,
                  text: form.errorAccesorios!,
                  onRetry: () => form.cargarAccesorios(Repositories.taller),
                )
              else if (form.accesorios.isEmpty)
                const _Aviso(
                  icon: Icons.inventory_2_outlined,
                  text: 'La orden no tiene accesorios para registrar.',
                )
              else ...[
              // Seleccionar / deseleccionar todo (Wrap evita el desborde
              // horizontal cuando no hay espacio suficiente).
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 14),
                child: Wrap(
                  spacing: 20,
                  runSpacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _RadioOption(
                      label: 'Seleccionar Todo',
                      selected: allSelected,
                      onTap: () => form.setAllAccessories(true),
                    ),
                    _RadioOption(
                      label: 'Deseleccionar Todo',
                      selected: noneSelected,
                      onTap: () => form.setAllAccessories(false),
                    ),
                  ],
                ),
              ),
              const Divider(height: 24),
              for (final a in form.accesorios)
                CheckboxListTile(
                  dense: true,
                  controlAffinity: ListTileControlAffinity.leading,
                  activeColor: AppColors.steel,
                  value: a.selected,
                  onChanged: (val) => form.toggleAccessory(a, val ?? false),
                  title: Text(a.name),
                ),
              ],
              const SizedBox(height: 8),
            ],
          ),
        ),
      ],
    );
  }
}

/// Mensaje dentro de la tarjeta (error o lista vacía), con reintento opcional.
class _Aviso extends StatelessWidget {
  const _Aviso({required this.icon, required this.text, this.onRetry});

  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
      child: Column(
        children: [
          Icon(icon, color: Colors.black38, size: 32),
          const SizedBox(height: 8),
          Text(
            text,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.black54),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh),
              label: const Text('Reintentar'),
            ),
          ],
        ],
      ),
    );
  }
}

class _RadioOption extends StatelessWidget {
  const _RadioOption({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(4),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              selected
                  ? Icons.radio_button_checked
                  : Icons.radio_button_unchecked,
              size: 20,
              color: selected ? AppColors.steel : Colors.black45,
            ),
            const SizedBox(width: 6),
            Text(label),
          ],
        ),
      ),
    );
  }
}
