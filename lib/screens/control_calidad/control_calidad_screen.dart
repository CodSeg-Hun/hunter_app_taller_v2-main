import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../models/control_calidad.dart';
import '../../models/photo_item.dart';
import '../../repositories/api_client.dart';
import '../../repositories/app_repositories.dart';
import '../../repositories/control_calidad_mapper.dart';
import '../../repositories/taller_repository.dart';
import '../../state/control_calidad_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/filter_panel.dart';
import '../../widgets/json_preview_dialog.dart';
import '../../widgets/photo_collection.dart';
import '../../widgets/respuesta_dialog.dart';

/// Sección Control de Calidad (index 3): procesos por rol (Técnico, Supervisor
/// y Entrega). El supervisor requiere el chequeo del técnico. Lo que el API aún
/// no tiene conserva su control y solo cambia el mensaje.
class ControlCalidadScreen extends StatefulWidget {
  const ControlCalidadScreen({super.key});

  @override
  State<ControlCalidadScreen> createState() => _ControlCalidadScreenState();
}

class _ControlCalidadScreenState extends State<ControlCalidadScreen> {
  final _state = ControlCalidadState();
  int _tab = 0;

  @override
  void dispose() {
    _state.dispose();
    super.dispose();
  }

  static const _fases = [
    _FaseHeader(
      titulo: 'Técnico',
      descripcion: 'Proceso del técnico: toma y sube las fotos de soporte del '
          'chequeo (máx 10).',
      icon: Icons.photo_camera_outlined,
      color: Color(0xFF1D4ED8), // azul
    ),
    _FaseHeader(
      titulo: 'Supervisor (Calidad)',
      descripcion: 'Proceso de calidad: requiere el chequeo del técnico. '
          'Califica los parámetros y aprueba o rechaza.',
      icon: Icons.fact_check_outlined,
      color: Color(0xFFEA580C), // naranja
    ),
    _FaseHeader(
      titulo: 'Entrega',
      descripcion: 'Proceso independiente, por orden chequeada: requiere el '
          'chequeo del técnico. Marca un servicio para ejecutar su comando.',
      icon: Icons.assignment_turned_in_outlined,
      color: Color(0xFF15803D), // verde
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        SubTabBar(
          labels: const ['Técnico', 'Supervisor', 'Entrega'],
          activeIndex: _tab,
          onTap: (i) => setState(() => _tab = i),
        ),
        _fases[_tab],
        Expanded(
          child: ListenableBuilder(
            listenable: _state,
            builder: (context, _) {
              switch (_tab) {
                case 0:
                  return _TecnicoTab(state: _state);
                case 1:
                  return _SupervisorTab(state: _state);
                default:
                  return _EntregaTab(state: _state);
              }
            },
          ),
        ),
      ],
    );
  }
}

/// Cabecera de cada proceso. Son procesos por rol, no pasos sucesivos.
class _FaseHeader extends StatelessWidget {
  const _FaseHeader({
    required this.titulo,
    required this.descripcion,
    required this.icon,
    required this.color,
  });

  final String titulo;
  final String descripcion;
  final IconData icon;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        border: Border(bottom: BorderSide(color: color, width: 2.5)),
      ),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Row(
        children: [
          CircleAvatar(
            radius: 20,
            backgroundColor: color,
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  titulo,
                  style: TextStyle(
                    color: color,
                    fontWeight: FontWeight.w700,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  descripcion,
                  style: const TextStyle(
                      color: AppColors.textMuted, fontSize: 12, height: 1.25),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Barra de consulta por O/Servicio o Chasis, reutilizada por las 3 fases.
class _ConsultaBar extends StatelessWidget {
  const _ConsultaBar({
    required this.osCtrl,
    required this.chasisCtrl,
    required this.onSearch,
    required this.onClear,
    this.showChasis = true,
  });

  final TextEditingController osCtrl;
  final TextEditingController chasisCtrl;
  final VoidCallback onSearch;
  final VoidCallback onClear;
  final bool showChasis;

  @override
  Widget build(BuildContext context) {
    return FilterPanel(
      onSearch: onSearch,
      onClear: onClear,
      activeChips: [
        if (osCtrl.text.trim().isNotEmpty) 'OS: ${osCtrl.text.trim()}',
        if (showChasis && chasisCtrl.text.trim().isNotEmpty)
          'Chasis: ${chasisCtrl.text.trim()}',
      ],
      fields: [
        FilterField(
            label: 'Orden Servicio',
            controller: osCtrl,
            numeric: true,
            maxLength: 12,
            onSubmit: onSearch),
        if (showChasis)
          FilterField(
              label: 'Chasis',
              controller: chasisCtrl,
              maxLength: 17,
              onSubmit: onSearch),
      ],
    );
  }
}

/// O/Servicio encontrada en el API (ConsultarDatosControlNetsuite opciones
/// 1, 2 y 3): los datos que muestran la tarjeta y las cabeceras.
class _OrdenApi {
  _OrdenApi(this.consulta);
  final ControlConsulta consulta;

  ControlOT get ot => consulta.ordenes.first;
  ControlDispositivo? get _d => consulta.dispositivo;

  /// "OS1025141809" (también la clave del avance local de la orden).
  String get os => 'OS${ot.ordenServicio}';

  /// Id de la orden de servicio (`idordenservicio`, 3447728).
  String get idOrden => ot.idOrdenServicio;
  String get cliente => _d?.cliente ?? '';
  String get producto => ot.descripcion;
  String get resumenVehiculo => _d?.vehiculo ?? '';
  String get chasis =>
      ControlCalidadMapper.datoVehiculo(resumenVehiculo, 'CHA');
  String get marcaModelo =>
      '${ControlCalidadMapper.datoVehiculo(resumenVehiculo, 'MAR')} / '
      '${ControlCalidadMapper.datoVehiculo(resumenVehiculo, 'MOD')}';
}

/// Píldora del estado de calidad (técnico + supervisor) de una O/Servicio.
List<({String label, PillKind kind})> _estadoOrden(OrderQuality q) {
  final pills = <({String label, PillKind kind})>[];
  if (q.supervisorAprobado == true) {
    pills.add((label: 'Aprobado', kind: PillKind.success));
  } else if (q.supervisorAprobado == false) {
    pills.add((label: 'Rechazado', kind: PillKind.danger));
  } else if (q.tecnicoGuardado) {
    pills.add((label: 'Chequeo listo', kind: PillKind.info));
  } else {
    pills.add((label: 'Sin chequeo', kind: PillKind.neutral));
  }
  return pills;
}

/// Lista de O/Servicio para elegir, con el estado de calidad de cada una.
class _OrdenSelector extends StatelessWidget {
  const _OrdenSelector({
    required this.orders,
    required this.onSelect,
    required this.state,
  });

  final List<_OrdenApi> orders;
  final ValueChanged<_OrdenApi> onSelect;
  final ControlCalidadState state;

  @override
  Widget build(BuildContext context) {
    if (orders.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('No hay O/Servicio para el criterio de búsqueda.',
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.black54)),
        ),
      );
    }
    return ListView(
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(16, 12, 16, 4),
          child: Text('Selecciona una O/Servicio para continuar',
              style: TextStyle(
                  color: Colors.black54,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600)),
        ),
        for (final o in orders)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 12, 6),
            child: Card(
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: () => onSelect(o),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      const CircleAvatar(
                        radius: 20,
                        backgroundColor: AppColors.primarySoft,
                        child: Icon(Icons.directions_car,
                            color: AppColors.primary, size: 20),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(o.os,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.primary,
                                    fontSize: 13)),
                            const SizedBox(height: 2),
                            Text(o.cliente,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5)),
                            const SizedBox(height: 2),
                            Text('${o.marcaModelo} · ${o.chasis}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textMuted)),
                            const SizedBox(height: 6),
                            Wrap(
                              spacing: 6,
                              runSpacing: 4,
                              children: [
                                for (final e
                                    in _estadoOrden(state.forOrder(o.os)))
                                  StatusPill(e.label, kind: e.kind),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.chevron_right, color: Colors.black38),
                    ],
                  ),
                ),
              ),
            ),
          ),
        const SizedBox(height: 12),
      ],
    );
  }
}

/// Cabecera con la O/Servicio elegida. Sin botón "Cambiar": se usa Limpiar o
/// una nueva búsqueda.
class _SeleccionHeader extends StatelessWidget {
  const _SeleccionHeader({required this.order});

  final _OrdenApi order;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: AppColors.primarySoft,
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Row(
        children: [
          const Icon(Icons.check_circle, size: 18, color: AppColors.primary),
          const SizedBox(width: 8),
          Expanded(
            child: Text('${order.os} · ${order.cliente}',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontWeight: FontWeight.w600,
                    fontSize: 12.5,
                    color: AppColors.primary)),
          ),
        ],
      ),
    );
  }
}

/// Panel que bloquea una fase hasta que se cumpla el paso anterior.
class _LockedPanel extends StatelessWidget {
  const _LockedPanel({required this.mensaje});

  final String mensaje;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.lock_outline, size: 48, color: Colors.black26),
            const SizedBox(height: 12),
            Text(
              mensaje,
              textAlign: TextAlign.center,
              style: const TextStyle(
                  color: Colors.black54, fontSize: 13.5, height: 1.35),
            ),
          ],
        ),
      ),
    );
  }
}

/// Cabecera de sección obligatoria con indicador de completitud (para que el
/// supervisor vea qué le falta calificar antes de aprobar).
class _ObligatorioHeader extends StatelessWidget {
  const _ObligatorioHeader(this.titulo, this.completo);
  final String titulo;
  final bool completo;

  @override
  Widget build(BuildContext context) {
    return SectionHeader(
      titulo,
      trailing: StatusPill(
        completo ? 'Completo' : 'Obligatorio',
        kind: completo ? PillKind.success : PillKind.warning,
      ),
    );
  }
}

/// Búsqueda común de las 3 fases: *Buscar* consulta la OS
/// (ConsultarDatosControlNetsuite 3 → 1 y 2); al elegirla se abre su detalle.
abstract class _BusquedaState<T extends StatefulWidget> extends State<T> {
  final osCtrl = TextEditingController();
  final chasisCtrl = TextEditingController();
  List<_OrdenApi> resultados = const [];
  _OrdenApi? order;
  bool cargando = false;
  bool buscado = false;
  String? error;
  int _revision = 0;

  ControlCalidadState get calidad;

  @override
  void dispose() {
    osCtrl.dispose();
    chasisCtrl.dispose();
    super.dispose();
  }

  /// Al elegir una O/Servicio (Supervisor y Entrega consultan el 3S).
  void alSeleccionar(_OrdenApi o) {}

  /// Mensaje cuando la consulta de la orden (NetSuite opción 1) no trae
  /// nada; `null` = solo la lista vacía. Lógica de Android por proceso.
  String? get mensajeSinOrden => null;

  void mostrarMensaje(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      backgroundColor: AppColors.editable,
      content: Text(texto),
    ));
  }

  void seleccionar(_OrdenApi o) {
    setState(() => order = o);
    alSeleccionar(o);
  }

  Future<void> buscar() async {
    FocusScope.of(context).unfocus();
    final os = ControlCalidadMapper.numeroOs(osCtrl.text);
    final chasis = chasisCtrl.text.trim().toUpperCase();
    final rev = ++_revision;
    if (os.isEmpty) {
      // El API busca por Orden Servicio (no por chasis).
      setState(() {
        order = null;
        resultados = const [];
        buscado = true;
        cargando = false;
        error = chasis.isEmpty
            ? 'Ingresa la Orden Servicio para buscar.'
            : 'La búsqueda es por Orden Servicio: ingrésala para buscar '
                '(el chasis solo filtra el resultado).';
      });
      return;
    }
    setState(() {
      order = null;
      cargando = true;
      buscado = true;
      error = null;
    });
    try {
      final c = await Repositories.taller.fetchControlCalidad(os);
      if (!mounted || rev != _revision) return;
      setState(() {
        resultados = [
          if (c.ordenes.isNotEmpty) _OrdenApi(c),
        ].where((o) => chasis.isEmpty || o.chasis.contains(chasis)).toList();
        cargando = false;
      });
      final mensaje = mensajeSinOrden;
      if (c.ordenes.isEmpty && mensaje != null) mostrarMensaje(mensaje);
    } on ApiException catch (e) {
      if (!mounted || rev != _revision) return;
      setState(() {
        resultados = const [];
        error = e.message;
        cargando = false;
      });
    }
  }

  void limpiar() {
    FocusScope.of(context).unfocus();
    _revision++;
    osCtrl.clear();
    chasisCtrl.clear();
    setState(() {
      order = null;
      resultados = const [];
      cargando = false;
      buscado = false;
      error = null;
    });
  }

  /// Lista de O/Servicio, o el estado de la búsqueda (cargando, error, inicio).
  Widget selector() {
    if (cargando) return const Center(child: CircularProgressIndicator());
    if (error != null || !buscado) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Text(
              error ?? 'Ingresa la Orden Servicio y pulsa Buscar.',
              textAlign: TextAlign.center,
              style: TextStyle(
                  color:
                      error != null ? AppColors.editable : Colors.black54)),
        ),
      );
    }
    return _OrdenSelector(
        orders: resultados, onSelect: seleccionar, state: calidad);
  }
}

/// Supervisor y Entrega: al elegir la OS, consultas del 3S y comandos
/// (ConsultarDatosControl 1, 2 y 5 y ConsultarComando).
abstract class _ConDatos3sState<T extends StatefulWidget>
    extends _BusquedaState<T> {
  ControlSupervisorExtra? extra;
  int _revExtra = 0;

  /// Tras cargar el 3S (para preparar fotos, etc.).
  void alCargar(ControlSupervisorExtra e) {}

  @override
  void alSeleccionar(_OrdenApi o) async {
    final rev = ++_revExtra;
    setState(() => extra = null);
    final e = await Repositories.taller.fetchControlSupervisor(o.consulta);
    if (!mounted || rev != _revExtra || order != o) return;
    setState(() {
      extra = e;
      alCargar(e);
    });
  }

  /// El técnico ya hizo su chequeo: lo guardó aquí o el API trae sus fotos
  /// (ConsultarDatosControl opción 5, origen CDC).
  bool tecnicoListo(_OrdenApi o) =>
      calidad.forOrder(o.os).tecnicoGuardado ||
      (extra?.fotosTecnico.isNotEmpty ?? false);

  /// Mientras llega el 3S.
  Widget cargandoPanel(_OrdenApi o) => Column(
    children: [
      _SeleccionHeader(order: o),
      const Expanded(child: Center(child: CircularProgressIndicator())),
    ],
  );

  /// Sección sin datos del API: texto simple, sin datos de ejemplo; el detalle
  /// (código HTTP, cuerpo) se ve en la Traza del API.
  Widget sinDatos(String que) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
    child: Text('Sin $que.',
        style: const TextStyle(color: Colors.black45, fontSize: 12.5)),
  );
}

// ---- TÉCNICO: datos del producto + fotos (máx 10) ----
class _TecnicoTab extends StatefulWidget {
  const _TecnicoTab({required this.state});
  final ControlCalidadState state;

  @override
  State<_TecnicoTab> createState() => _TecnicoTabState();
}

class _TecnicoTabState extends _BusquedaState<_TecnicoTab> {
  bool _guardando = false;

  @override
  ControlCalidadState get calidad => widget.state;

  /// Android (técnico): `resControlProducto` vacío → "No existen Datos".
  @override
  String? get mensajeSinOrden => 'No existen Datos';

  /// *Guardar chequeo*: sube las fotos de soporte (ImagentoServerRecepcion,
  /// origen CDC, `orden` = id de la orden de servicio), una por llamada.
  Future<void> _guardar() async {
    final o = order!;
    final q = calidad.forOrder(o.os);
    if (q.fotosTecnico.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          backgroundColor: AppColors.editable,
          content: Text('Agrega al menos una foto de soporte para guardar el '
              'chequeo.')));
      return;
    }
    final s = Repositories.session;
    final cuerpos = [
      for (var i = 0; i < q.fotosTecnico.length; i++)
        if (!q.fotosTecnico[i].enviada)
          ControlCalidadMapper.foto(
            orden: o.ot.ordenServicio,
            ordenServicio: o.idOrden,
            usuario: s?.usuarioId ?? '',
            subsidiaria: s?.subsidiaria.codigo ?? '',
            secuencial: i + 1,
            base64: '<base64 ${q.fotosTecnico[i].base64.length} caracteres>',
            comentario: q.fotosTecnico[i].caption.trim(),
          ),
    ];
    if (cuerpos.isNotEmpty) {
      final enviar = await JsonPreviewDialog.mostrar(
        context,
        JsonPreviewDialog(
          json: JsonPreviewDialog.formatear(
              cuerpos.length == 1 ? cuerpos.single : cuerpos),
          subtitulo: 'POST /ImagentoServerRecepcion · '
              '${cuerpos.length == 1 ? '1 foto' : '${cuerpos.length} fotos, una '
                  'llamada por foto'} · todavía no se ha enviado',
        ),
      );
      if (enviar != true || !mounted) return;
    }
    setState(() => _guardando = true);
    final errores = <String>[];
    for (var i = 0; i < q.fotosTecnico.length; i++) {
      final f = q.fotosTecnico[i];
      if (f.enviada) continue;
      try {
        await Repositories.taller.enviarFotoControl(
          orden: o.ot.ordenServicio,
          ordenServicio: o.idOrden,
          secuencial: i + 1,
          base64: f.base64,
          comentario: f.caption.trim(),
        );
        f.enviada = true;
      } on ApiException catch (e) {
        errores.add('Foto ${i + 1}: ${e.detalle}');
      }
    }
    // Solo si en este guardado se subió algo y no falló ninguna foto.
    if (cuerpos.isNotEmpty && errores.isEmpty) {
      unawaited(Repositories.taller.actualizarOrden(
        EventoOrden.calidadTecnico,
        ordenId: o.idOrden,
        orden: o.os,
      ));
    }
    if (!mounted) return;
    setState(() => _guardando = false);
    if (errores.isNotEmpty) {
      await RespuestaDialog.mostrar(
        context,
        RespuestaDialog(
          metodo: 'POST /ImagentoServerRecepcion (CDC)',
          ok: false,
          texto: errores.join('\n\n'),
        ),
      );
      return;
    }
    calidad.guardarTecnico(o.os);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: AppColors.primary,
        content: Text('Chequeo del técnico guardado para ${o.os}.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final o = order;
    final q = o == null ? null : calidad.forOrder(o.os);
    return Column(
      children: [
        _ConsultaBar(
            osCtrl: osCtrl,
            chasisCtrl: chasisCtrl,
            onSearch: buscar,
            onClear: limpiar),
        Expanded(
          child: o == null
              ? selector()
              : ListView(
                  children: [
                    _SeleccionHeader(order: o),
                    const SectionHeader('Datos del Producto'),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: Text(
                        'Orden Servicio ${o.os} · ${o.producto}\n'
                        'Vehículo: ${o.marcaModelo}',
                        style: const TextStyle(fontSize: 12.5, height: 1.4),
                      ),
                    ),
                    PhotoCollectionField(
                      items: q!.fotosTecnico,
                      onChanged: calidad.notify,
                      title: 'Fotos de soporte',
                      maxPhotos: ControlCalidadState.maxFotos,
                      captionLabel: 'Comentario',
                      readOnly: _guardando,
                    ),
                    Padding(
                      padding: const EdgeInsets.all(12),
                      child: SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: _guardando ? null : _guardar,
                          icon: _guardando
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2, color: Colors.white))
                              : Icon(q.tecnicoGuardado
                                  ? Icons.check_circle
                                  : Icons.save),
                          label: Text(_guardando
                              ? 'Guardando…'
                              : q.tecnicoGuardado
                              ? 'Chequeo guardado'
                              : 'Guardar chequeo'),
                        ),
                      ),
                    ),
                  ],
                ),
        ),
      ],
    );
  }
}

// ---- SUPERVISOR: califica vehículo y producto; ve fotos del técnico ----
class _SupervisorTab extends StatefulWidget {
  const _SupervisorTab({required this.state});
  final ControlCalidadState state;

  @override
  State<_SupervisorTab> createState() => _SupervisorTabState();
}

class _SupervisorTabState extends _ConDatos3sState<_SupervisorTab> {
  bool _grabando = false;

  /// Fotos del técnico que se pueden abrir, y cuántas llegaron dañadas.
  List<PhotoItem> _fotos = const [];
  int _fotosDanadas = 0;

  @override
  ControlCalidadState get calidad => widget.state;

  /// Android (supervisor): sin la orden tampoco puede continuar.
  @override
  String? get mensajeSinOrden => _sinDatosMensaje;

  static const _sinDatosMensaje =
      'No puede continuar en el proceso faltan datos';

  /// Como Android (`onPostExecute` del supervisor): si cualquiera de las 5
  /// consultas no trae datos, no se puede grabar y se avisa.
  List<String> _faltan(ControlConsulta c) => [
    // vehículo: ConsultarDatosControl 1 · orden: ConsultarDatosControlNetsuite
    // 1 · parámetros: ConsultarDatosControlNetsuite 2 · fotos:
    // ConsultarDatosControl 5 · calificaciones: ConsultarDatosControl 2.
    if (_paramsVehiculo.isEmpty) 'datos del vehículo',
    if (c.ordenes.isEmpty) 'datos de la orden',
    if (c.parametros.isEmpty) 'parámetros a calificar',
    if (!(extra?.fotos.conDatos ?? false)) 'fotos del técnico',
    if (extra?.calificaciones.isEmpty ?? true) 'calificaciones',
  ];

  @override
  void alCargar(ControlSupervisorExtra e) {
    final o = order;
    if (o != null && _faltan(o.consulta).isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) mostrarMensaje(_sinDatosMensaje);
      });
    }
    final ok = <PhotoItem>[];
    var danadas = 0;
    for (final f in e.fotosTecnico) {
      final bytes = _decodificar(f.imagen);
      if (bytes == null) {
        danadas++;
      } else {
        ok.add(PhotoItem(bytes: bytes));
      }
    }
    _fotos = ok;
    _fotosDanadas = danadas;
  }

  /// Base64 → bytes; `null` si llega dañado. En Desa el backend lo devuelve en
  /// MAYÚSCULAS y no se puede recuperar.
  static Uint8List? _decodificar(String b64) {
    final s = b64.contains(',') ? b64.substring(b64.indexOf(',') + 1) : b64;
    if (s.length > 100 && !s.contains(RegExp('[a-z]'))) return null;
    try {
      return base64Decode(s);
    } on FormatException {
      return null;
    }
  }

  /// Combo de ConsultarDatosControl opción 2 (solo BUENO y MALO).
  List<ControlCalificacion> get _calificaciones =>
      (extra?.calificaciones.isNotEmpty ?? false)
      ? extra!.calificaciones
      : ControlCalidadMapper.calificacionesSinCombo;

  List<ControlParamVehiculo> get _paramsVehiculo =>
      extra?.paramsVehiculo ?? const [];

  Set<String> get _validos => {for (final c in _calificaciones) c.codigo};

  bool get _vehiculoCalificado =>
      _paramsVehiculo.isNotEmpty &&
      _paramsVehiculo.every((p) => _validos.contains(p.calificacion));

  bool _productoCalificado(ControlConsulta c) =>
      c.parametros.isNotEmpty &&
      c.parametros.every((p) => _validos.contains(p.cal));

  /// Fila: parámetro + combo de calificación (empieza en "Seleccione").
  Widget _fila(String etiqueta, String valor, ValueChanged<String> alCambiar) {
    final items = _calificaciones;
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(etiqueta, style: const TextStyle(fontSize: 12.5)),
          ),
          SizedBox(
            width: 130,
            child: DropdownButtonFormField<String>(
              initialValue: items.any((c) => c.codigo == valor) ? valor : null,
              isExpanded: true,
              isDense: true,
              hint: const Text('Seleccione', style: TextStyle(fontSize: 11)),
              style: const TextStyle(fontSize: 12, color: Colors.black87),
              items: [
                for (final c in items)
                  DropdownMenuItem(value: c.codigo, child: Text(c.etiqueta)),
              ],
              onChanged: _grabando
                  ? null
                  : (v) => setState(() => alCambiar(v ?? valor)),
            ),
          ),
        ],
      ),
    );
  }

  /// *Aprobar*: exige todo calificado y graba con GuardarCabecera (vista del
  /// JSON y *Enviar*). Los parámetros en MALO (002) van en los listados.
  Future<void> _aprobar() async {
    final o = order!;
    final c = o.consulta;
    if (!_vehiculoCalificado || !_productoCalificado(c)) {
      final falta = !_vehiculoCalificado
          ? 'todos los parámetros del vehículo'
          : 'todos los parámetros de producto';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.editable,
          content: Text('Debe calificar $falta antes de aprobar.'),
        ),
      );
      return;
    }
    final s = Repositories.session;
    final dto = ControlCalidadMapper.cabecera(
      c: c,
      usuario: s?.usuarioId ?? '',
      subsidiaria: s?.subsidiaria.codigo ?? '',
      listadoVehiculo: ControlCalidadMapper.listadoVehiculo(_paramsVehiculo),
    );
    final enviar = await JsonPreviewDialog.mostrar(
      context,
      JsonPreviewDialog(
        json: JsonPreviewDialog.formatear(dto),
        subtitulo: 'POST /GuardarCabecera · todavía no se ha enviado',
      ),
    );
    if (enviar != true || !mounted) return;
    setState(() => _grabando = true);
    try {
      final r = await Repositories.taller.guardarCabecera(dto);
      unawaited(Repositories.taller.actualizarOrden(
        EventoOrden.calidadSupervisor,
        ordenId: o.idOrden,
        orden: o.os,
      ));
      if (!mounted) return;
      // _grabando sigue activo hasta limpiar: Aprobar no se puede volver a
      // pulsar mientras se muestra la respuesta.
      await RespuestaDialog.mostrar(
        context,
        RespuestaDialog(
            metodo: 'POST /GuardarCabecera',
            ok: true,
            texto: r.trim().isEmpty ? 'Calificación grabada.' : r),
      );
      if (!mounted) return;
      calidad.setAprobacion(o.os, true);
      // Se limpia la pantalla para no confundir ni enviar dos veces la
      // misma OS.
      limpiar();
      setState(() => _grabando = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.accent,
          content: Text(
              'Control de calidad APROBADO por el supervisor (${o.os}).'),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _grabando = false);
      await RespuestaDialog.mostrar(
        context,
        RespuestaDialog(
            metodo: 'POST /GuardarCabecera',
            ok: false,
            texto: RespuestaDialog.deError(e)),
      );
    }
  }

  /// *Rechazar*: aún no tiene ruta en el API; conserva el botón original y
  /// solo avisa (no se envía nada).
  void _rechazar() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        backgroundColor: AppColors.editable,
        content: Text('Rechazar aún no tiene ruta en el API: no se envió nada.'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final o = order;
    return Column(
      children: [
        _ConsultaBar(
            osCtrl: osCtrl,
            chasisCtrl: chasisCtrl,
            onSearch: buscar,
            onClear: limpiar),
        Expanded(
          child: o == null
              ? selector()
              : extra == null
              ? cargandoPanel(o)
              // Como Android: se muestra lo que llegó; si falta algo, no se
              // puede grabar (ver _faltan).
              : _detalle(o),
        ),
      ],
    );
  }

  Widget _detalle(_OrdenApi o) {
    final c = o.consulta;
    final q = calidad.forOrder(o.os);
    return ListView(
      children: [
        _SeleccionHeader(order: o),
        const SectionHeader('Datos del Producto'),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Text(
            'Orden Servicio ${o.os} · ${o.producto}',
            style: const TextStyle(fontSize: 12.5),
          ),
        ),
        _ObligatorioHeader('Datos del Vehículo', _vehiculoCalificado),
        if (_paramsVehiculo.isEmpty)
          sinDatos('datos del vehículo'),
        for (final p in _paramsVehiculo)
          _fila(p.descripcion, p.calificacion, (v) => p.calificacion = v),
        _ObligatorioHeader('Calificar Productos', _productoCalificado(c)),
        if (c.parametros.isEmpty)
          const Padding(
            padding: EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Text(
                'Sin parámetros para calificar.',
                style: TextStyle(color: Colors.black45, fontSize: 12.5)),
          ),
        // Con varias O/T cada parámetro sale una vez y su calificación vale
        // para todas (se envía una por item).
        for (final g in ControlCalidadMapper.porParametro(c.parametros))
          _fila(g.first.parametro, g.first.cal, (v) {
            for (final p in g) {
              p.cal = v;
            }
          }),
        if (_fotos.isEmpty && _fotosDanadas == 0)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(
              child: Text('El técnico aún no ha subido fotos.',
                  style: TextStyle(color: Colors.black38)),
            ),
          )
        else ...[
          if (_fotos.isNotEmpty)
            PhotoCollectionField(
              items: _fotos,
              onChanged: () {},
              title: 'Fotos del Técnico',
              readOnly: true,
            ),
          if (_fotosDanadas > 0)
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
              child: Text(
                  // Base64 dañado por el backend (ver _decodificar).
                  _fotosDanadas == 1
                      ? 'No se pudo mostrar 1 foto del técnico.'
                      : 'No se pudieron mostrar $_fotosDanadas fotos del '
                          'técnico.',
                  style: const TextStyle(
                      color: AppColors.editable, fontSize: 12.5)),
            ),
        ],
        if (q.supervisorAprobado != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 0),
            child: Align(
              alignment: Alignment.centerLeft,
              child: StatusPill(
                q.supervisorAprobado! ? 'Aprobado' : 'Rechazado',
                kind: q.supervisorAprobado!
                    ? PillKind.success
                    : PillKind.danger,
              ),
            ),
          ),
        // Android: si falta algún dato, el botón de grabar no se muestra.
        if (_faltan(c).isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
            child: Text(
              '$_sinDatosMensaje: ${_faltan(c).join(', ')}.',
              style: const TextStyle(
                  color: AppColors.editable,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600),
            ),
          )
        else
        Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: _grabando ? null : _aprobar,
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.accent),
                  icon: _grabando
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.check),
                  label: const Text('Aprobar'),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: _grabando ? null : _rechazar,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.editable,
                    side: const BorderSide(color: AppColors.editable),
                  ),
                  icon: const Icon(Icons.close),
                  label: const Text('Rechazar'),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
      ],
    );
  }
}

// ---- ENTREGA: datos del dispositivo + servicios (comandos) ----
class _EntregaTab extends StatefulWidget {
  const _EntregaTab({required this.state});
  final ControlCalidadState state;

  @override
  State<_EntregaTab> createState() => _EntregaTabState();
}

class _EntregaTabState extends _ConDatos3sState<_EntregaTab> {
  /// Comando que se está enviando a la unidad.
  ControlComando? _ejecutando;

  /// `result` (o el aviso de error) de cada comando ejecutado, por código.
  final _resultado = <String, ({bool ok, String texto})>{};

  @override
  ControlCalidadState get calidad => widget.state;

  @override
  void alCargar(ControlSupervisorExtra e) => _resultado.clear();

  /// Como Android: tocar un servicio ejecuta ESE comando (confirmación, JSON en
  /// debug y `POST /EjecutarComando`, que va a la unidad real). El `result`
  /// queda debajo del servicio.
  Future<void> _ejecutar(ControlComando cmd) async {
    if (_ejecutando != null) return;
    final si = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Mensaje de confirmación'),
        content: Text.rich(TextSpan(children: [
          const TextSpan(
              text: 'Está seguro que desea ejecutar el comando : ',
              style: TextStyle(color: Color(0xFF30535F))),
          TextSpan(
              text: cmd.nombreComando,
              style: const TextStyle(
                  color: Color(0xFF004993), fontWeight: FontWeight.w600)),
        ])),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('No')),
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Sí')),
        ],
      ),
    );
    if (si != true || !mounted) return;
    final o = order!;
    final s = Repositories.session;
    final dto = ControlCalidadMapper.ejecutarComando(
      cmd: cmd,
      orden: o.idOrden,
      usuario: s?.usuarioId ?? '',
      subsidiaria: s?.subsidiaria.codigo ?? '',
    );
    final enviar = await JsonPreviewDialog.mostrar(
      context,
      JsonPreviewDialog(
        json: JsonPreviewDialog.formatear(dto),
        subtitulo: 'POST /EjecutarComando · todavía no se ha enviado',
      ),
    );
    if (enviar != true || !mounted) return;
    setState(() => _ejecutando = cmd);
    try {
      final r = await Repositories.taller.ejecutarComando(dto);
      unawaited(Repositories.taller.actualizarOrden(
        EventoOrden.ejecutarComando,
        ordenId: o.idOrden,
        orden: o.os,
      ));
      if (!mounted) return;
      setState(() {
        _ejecutando = null;
        _resultado[cmd.codigoComando] =
            (ok: true, texto: r.isEmpty ? 'Comando enviado.' : r);
      });
    } on ApiException {
      // El detalle (HTTP, cuerpo) queda en la Traza del API.
      if (!mounted) return;
      setState(() {
        _ejecutando = null;
        _resultado[cmd.codigoComando] =
            (ok: false, texto: 'No se envió el comando.');
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final o = order;
    return Column(
      children: [
        _ConsultaBar(
            osCtrl: osCtrl,
            chasisCtrl: chasisCtrl,
            onSearch: buscar,
            onClear: limpiar,
            showChasis: false),
        Expanded(
          child: o == null
              ? selector()
              : extra == null
              ? cargandoPanel(o)
              // Proceso independiente, pero POR ORDEN CHEQUEADA: requiere el
              // chequeo del técnico; no depende de la aprobación del supervisor.
              : !tecnicoListo(o)
              ? Column(
                  children: [
                    _SeleccionHeader(order: o),
                    const Expanded(
                      child: _LockedPanel(
                        mensaje:
                            'La entrega es por orden chequeada.\n\n'
                            'El técnico debe realizar el chequeo de esta '
                            'O/Servicio antes de registrar la entrega.',
                      ),
                    ),
                  ],
                )
              : _detalle(o),
        ),
      ],
    );
  }

  Widget _detalle(_OrdenApi o) {
    final comandos = extra?.comandos ?? const <ControlComando>[];
    return ListView(
      children: [
        _SeleccionHeader(order: o),
        const SectionHeader('Datos del Dispositivo'),
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('Cliente: ${o.cliente}',
                  style: const TextStyle(
                      fontSize: 12.5, fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text('Vehículo: ${o.resumenVehiculo}',
                  style: const TextStyle(fontSize: 12, height: 1.35)),
            ],
          ),
        ),
        const SectionHeader('Detalle del Servicio'),
        if (comandos.isEmpty) sinDatos('servicios'),
        for (final cmd in comandos)
          CheckboxListTile(
            dense: true,
            controlAffinity: ListTileControlAffinity.leading,
            value: _resultado[cmd.codigoComando]?.ok ?? false,
            title: Text('Servicio ${cmd.nombreComando}',
                style: const TextStyle(fontSize: 12.5)),
            subtitle: _resultado[cmd.codigoComando] == null
                ? null
                : Text(_resultado[cmd.codigoComando]!.texto,
                    style: TextStyle(
                        fontSize: 11,
                        color: _resultado[cmd.codigoComando]!.ok
                            ? Colors.black54
                            : AppColors.editable)),
            secondary: _ejecutando == cmd
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : null,
            onChanged: _ejecutando != null ? null : (_) => _ejecutar(cmd),
          ),
        // Sin botón "Registrar entrega": Android no lo tiene.
        const SizedBox(height: 12),
      ],
    );
  }
}
