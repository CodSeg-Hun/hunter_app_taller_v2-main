import 'package:flutter/material.dart';

import '../../models/reception_models.dart';
import '../../repositories/api_client.dart';
import '../../repositories/app_repositories.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/filter_panel.dart';
import '../../widgets/responsive.dart';
import 'reception_detail_screen.dart';

/// Recepción de Vehículos: busca por Identificación u OS y muestra cliente y
/// vehículo. El [AppBar] y la barra de etapas los pone el [MainShell].
class ReceptionSection extends StatefulWidget {
  const ReceptionSection({super.key});

  static Widget detallePorDefecto(ServiceOrder order) =>
      ReceptionDetailScreen(order: order);

  /// Pantalla de detalle que se abre al tocar una orden (reemplazable en
  /// pruebas). Devuelve `true` si la recepción se guardó.
  @visibleForTesting
  static Widget Function(ServiceOrder order) detalle = detallePorDefecto;

  @override
  State<ReceptionSection> createState() => _ReceptionSectionState();
}

class _ReceptionSectionState extends State<ReceptionSection> {
  // Filtro por placa deshabilitado: se conserva el controlador para
  // reactivarlo descomentando el campo.
  final _placaCtrl = TextEditingController();
  final _idCtrl = TextEditingController();
  final _osCtrl = TextEditingController();

  // Por defecto se muestran todos los registros; la búsqueda filtra.
  List<ServiceOrder> _results = const [];
  bool _filtered = false;
  bool _loading = true;
  String? _error;

  /// Con ApiTaller no hay listado general: se inicia vacío.
  bool get _requiereCriterio => Repositories.taller.recepcionRequiereCriterio;

  /// *Buscar* se habilita con Identificación u OS.
  bool get _puedeBuscar =>
      _idCtrl.text.trim().isNotEmpty || _osCtrl.text.trim().isNotEmpty;

  void _alCambiarCriterio() => setState(() {});

  @override
  void initState() {
    super.initState();
    _idCtrl.addListener(_alCambiarCriterio);
    _osCtrl.addListener(_alCambiarCriterio);
    if (_requiereCriterio) {
      _loading = false;
    } else {
      _cargarTodos();
    }
  }

  @override
  void dispose() {
    _placaCtrl.dispose();
    _idCtrl.dispose();
    _osCtrl.dispose();
    super.dispose();
  }

  Future<void> _cargarTodos() async {
    if (_requiereCriterio) {
      setState(() {
        _results = const [];
        _error = null;
        _loading = false;
      });
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    final r = await Repositories.taller.fetchAllOrders();
    if (!mounted) return;
    setState(() {
      _results = r;
      _loading = false;
    });
  }

  Future<void> _search() async {
    // Sin Identificación ni OS no se busca (también al pulsar Enter en OS).
    if (!_puedeBuscar) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _loading = true;
      _error = null;
    });
    List<ServiceOrder> r = const [];
    String? error;
    try {
      r = await Repositories.taller.searchOrders(
        // placa: _placaCtrl.text, // filtro por placa deshabilitado
        identificacion: _idCtrl.text,
        os: _osCtrl.text,
      );
    } on ApiException catch (e) {
      error = e.message;
    }
    if (!mounted) return;
    setState(() {
      _filtered = true;
      _results = r;
      _error = error;
      _loading = false;
    });
  }

  void _clear() {
    FocusScope.of(context).unfocus();
    _placaCtrl.clear();
    _idCtrl.clear();
    _osCtrl.clear();
    _filtered = false;
    _cargarTodos();
  }

  /// Tras una recepción guardada, la búsqueda vuelve a quedar limpia; si se
  /// sale sin guardar, se conserva.
  Future<void> _open(ServiceOrder order) async {
    final guardada = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => ReceptionSection.detalle(order)),
    );
    if (guardada == true && mounted) _clear();
  }

  List<String> _chips() => [
        if (_placaCtrl.text.trim().isNotEmpty) 'Placa: ${_placaCtrl.text.trim()}',
        if (_idCtrl.text.trim().isNotEmpty) 'ID: ${_idCtrl.text.trim()}',
        if (_osCtrl.text.trim().isNotEmpty) 'OS: ${_osCtrl.text.trim()}',
      ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        FilterPanel(
          onSearch: _search,
          onClear: _clear,
          searchEnabled: _puedeBuscar,
          activeChips: _chips(),
          fields: [
            // Filtro por placa deshabilitado. Para reactivarlo, descomentar
            // este campo y `placa:` en _search.
            // FilterField(
            //     label: 'Placa/Serie',
            //     controller: _placaCtrl,
            //     hint: 'Placa',
            //     maxLength: 10),
            FilterField(
                label: 'Identificación',
                controller: _idCtrl,
                hint: 'Identificación',
                numeric: true,
                maxLength: 13),
            FilterField(
                label: 'OS',
                controller: _osCtrl,
                hint: 'OS',
                numeric: true,
                maxLength: 12,
                onSubmit: _search),
          ],
        ),
        Expanded(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : ListView(
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  children: _buildResults(),
                ),
        ),
      ],
    );
  }

  List<Widget> _buildResults() {
    final error = _error;
    if (error != null) {
      return [_Hint(icon: Icons.cloud_off, text: error)];
    }
    if (_results.isEmpty && !_filtered && _requiereCriterio) {
      return const [
        _Hint(
          icon: Icons.search,
          text: 'Ingresa identificación u OS para buscar.',
        ),
      ];
    }
    if (_results.isEmpty) {
      return const [
        _Hint(
          icon: Icons.search_off,
          text: 'No se encontraron coincidencias con el criterio de búsqueda.',
        ),
      ];
    }
    return [
      Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
        child: Text(
          _filtered
              ? '${_results.length} resultado(s) de la búsqueda'
              : 'Mostrando todos los registros (${_results.length})',
          style: const TextStyle(
            color: Colors.black54,
            fontSize: 12.5,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      AutoGrid(
        children: [
          for (final order in _results)
            _OrderCard(order: order, onTap: () => _open(order)),
        ],
      ),
    ];
  }
}

/// Tarjeta de resultado: datos del cliente + resumen del vehículo.
class _OrderCard extends StatelessWidget {
  const _OrderCard({required this.order, required this.onTap});

  final ServiceOrder order;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = order.client;
    final v = order.vehicle;
    return Card(
      clipBehavior: Clip.antiAlias,
      elevation: 1,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Datos de cliente
            Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _line('Cliente', c.name),
                  _line('Dirección', c.direccion),
                  _line('Teléfono', c.telefono),
                  _line('Email', c.email),
                ],
              ),
            ),
            const Divider(height: 1),
            // Datos del vehículo
            Container(
              color: AppColors.sectionBg,
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const CircleAvatar(
                    radius: 26,
                    backgroundColor: AppColors.primarySoft,
                    child: Icon(Icons.directions_car,
                        color: AppColors.primary, size: 28),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text(
                              order.os,
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppColors.steel,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              'C/V ${v.cv}',
                              style: const TextStyle(
                                color: Colors.black45,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                        // O/Trabajo y la descripción de su producto (`item`
                        // de ConsultaRecepcion; sin ella, `producto`).
                        if (order.ordenTrabajo.isNotEmpty ||
                            order.item.isNotEmpty ||
                            order.producto.isNotEmpty) ...[
                          const SizedBox(height: 4),
                          Text(
                            [
                              order.ordenTrabajo,
                              order.item.isNotEmpty
                                  ? order.item
                                  : order.producto,
                            ].where((t) => t.isNotEmpty).join(' · '),
                            style: const TextStyle(
                              color: AppColors.primary,
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                        const SizedBox(height: 6),
                        Text(
                          v.resumen,
                          style: const TextStyle(fontSize: 12.5, height: 1.4),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          v.comentario,
                          style: const TextStyle(
                            color: AppColors.label,
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.chevron_right, color: Colors.black38),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _line(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: const TextStyle(
                color: AppColors.label,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontSize: 12.5)),
          ),
        ],
      ),
    );
  }
}

class _Hint extends StatelessWidget {
  const _Hint({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: Colors.black26),
            const SizedBox(height: 16),
            Text(
              text,
              textAlign: TextAlign.center,
              style: const TextStyle(color: Colors.black54),
            ),
          ],
        ),
      ),
    );
  }
}
