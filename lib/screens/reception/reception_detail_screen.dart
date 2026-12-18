// HABILITAR SOLO PARA VER TRAZA: quitar cuando esté en producción.
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/ubicacion.dart';
import '../../models/reception_models.dart';
import '../../models/session_models.dart';
import '../../repositories/app_repositories.dart';
import '../../repositories/api_client.dart';
import '../../repositories/documento_pdf.dart';
import '../../repositories/recepcion_dto.dart';
import '../../state/envio_recepcion.dart';
import '../../state/reception_form.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/json_preview_dialog.dart';
import '../../widgets/respuesta_dialog.dart';
import 'acta_recepcion_screen.dart';
import 'tabs/accessories_tab.dart';
import 'tabs/photos_tab.dart';
import 'tabs/vehicle_data_tab.dart';

/// Detalle de recepción: pestañas Datos Vehículos, Accesorios y Fotos.
/// Se cierra con `true` si la recepción se guardó, para que la búsqueda se
/// limpie.
class ReceptionDetailScreen extends StatefulWidget {
  const ReceptionDetailScreen({
    super.key,
    required this.order,
    this.form,
    this.leerUbicacion = ubicacionActual,
  });

  final ServiceOrder order;

  /// Formulario ya creado (pruebas). Si es null se crea uno para [order]. La
  /// pantalla lo libera al cerrarse.
  final ReceptionForm? form;

  /// GPS al finalizar; las pruebas lo reemplazan.
  final Future<Coordenadas> Function() leerUbicacion;

  @override
  State<ReceptionDetailScreen> createState() => _ReceptionDetailScreenState();
}

class _ReceptionDetailScreenState extends State<ReceptionDetailScreen> {
  late final ReceptionForm _form = widget.form ?? ReceptionForm(widget.order);

  @override
  void initState() {
    super.initState();
    _form.cargarAccesorios(Repositories.taller);
  }

  @override
  void dispose() {
    _form.dispose();
    super.dispose();
  }

  bool _enviando = false;

  /// Leyendo el GPS antes de armar el JSON (hasta 15 s).
  bool _ubicando = false;

  /// Vive mientras la pantalla está abierta: si el usuario vuelve a enviar, no
  /// se repiten las fotos confirmadas.
  late final EnvioRecepcion _envio = EnvioRecepcion(repo: Repositories.taller);

  void _aviso(String texto) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(backgroundColor: AppColors.editable, content: Text(texto)),
    );
  }

  /// Arma el JSON, lo muestra y solo lo envía si el usuario pulsa *Enviar*.
  Future<void> _finish() async {
    final sesion = Repositories.session;
    if (sesion == null) {
      _aviso('Tu sesión terminó. Vuelve a iniciar sesión.');
      return;
    }
    // Ubicación al finalizar. Sin GPS se envía igual, con latitud y longitud
    // vacías, avisando el motivo.
    setState(() => _ubicando = true);
    Coordenadas? ubicacion;
    try {
      ubicacion = await widget.leerUbicacion();
    } on UbicacionException catch (e) {
      if (mounted) _aviso('${e.message} Se enviará sin ubicación.');
    }
    if (!mounted) return;
    setState(() => _ubicando = false);
    final dto = RecepcionDto.desde(
      form: _form,
      sesion: sesion,
      ubicacion: ubicacion,
    );
    final json = RecepcionDto.json(dto);
    // HABILITAR SOLO PARA VER TRAZA: quitar cuando esté en producción.
    if (kDebugMode) debugPrint('[GuardaRecepcionNuevo] $json');

    final faltan = _form.fotosRestantes;
    final enviar = await JsonPreviewDialog.mostrar(
      context,
      JsonPreviewDialog(
        json: json,
        subtitulo: 'POST /GuardaRecepcionNuevo · todavía no se ha enviado',
        aviso: faltan > 0 ? 'Faltan $faltan fotos para enviar.' : null,
        habilitado: faltan == 0,
      ),
    );
    if (enviar != true || !mounted) return;
    await _enviar(dto);
  }

  /// Envía en línea con animación: las fotos (una vez cada una, esperando
  /// todas las respuestas) y luego `GuardaRecepcionNuevo`.
  Future<void> _enviar(Map<String, String> dto) async {
    final sesion = Repositories.session;
    if (sesion == null) {
      _aviso('Tu sesión terminó. Vuelve a iniciar sesión.');
      return;
    }
    // Bloqueado hasta el final (acta incluida): si se libera antes, Finalizar
    // se puede volver a pulsar mientras se genera el acta y la pantalla se
    // cierra dos veces.
    setState(() => _enviando = true);
    final resultado = await showDialog<ResultadoEnvio>(
      context: context,
      barrierDismissible: false,
      builder: (_) => _DialogoEnvio(
        envio: _envio,
        enviar: () => _envio.enviar(form: _form, dto: dto, sesion: sesion),
        os: widget.order.os,
        accesorios: _form.accesoriosSeleccionados,
      ),
    );
    if (!mounted) return;
    if (resultado == null) {
      setState(() => _enviando = false);
      return;
    }
    if (!resultado.yaRegistrada) {
      // El acta ya existe: el cliente la revisa y firma (opcional), como en
      // Salida (ActaEntregaScreen).
      final firma = await Navigator.push<String>(
        context,
        MaterialPageRoute(
            builder: (_) => ActaRecepcionScreen(order: widget.order)),
      );
      if (!mounted) return;
      await _generarActa(sesion, firma ?? '');
      if (!mounted) return;
    }
    Navigator.pop(context, true); // vuelve a la búsqueda: limpiar
  }

  /// Generando el acta firmada (GenerarDocumentoPdf tarda varios segundos).
  bool _generandoActa = false;

  /// Acta de recepción en PDF con la [firma] del cliente (vacía si no firmó):
  /// si falla se puede reintentar, porque la recepción ya quedó registrada.
  Future<void> _generarActa(UserSession sesion, String firma) async {
    final dto = DocumentoPdf.deOrden(
      widget.order,
      tipo: DocumentoPdf.recepcion,
      usuario: sesion.usuarioId,
      subsidiaria: sesion.subsidiaria.codigo,
      firma: firma,
    );
    while (mounted) {
      try {
        setState(() => _generandoActa = true);
        final String resp;
        try {
          resp = await Repositories.taller.generarDocumentoPdf(dto);
        } finally {
          if (mounted) setState(() => _generandoActa = false);
        }
        if (!mounted) return;
        await RespuestaDialog.mostrar(
          context,
          RespuestaDialog(
              metodo: 'POST /GenerarDocumentoPdf', ok: true, texto: resp),
        );
        return;
      } on ApiException catch (e) {
        if (!mounted) return;
        final reintentar = await RespuestaDialog.mostrar(
          context,
          RespuestaDialog(
            metodo: 'POST /GenerarDocumentoPdf',
            ok: false,
            texto: 'No se generó el acta de recepción con la firma del '
                'cliente.\n${RespuestaDialog.deError(e)}',
            accion: 'Reintentar',
          ),
        );
        if (reintentar != true) return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_enviando,
      child: Stack(
        children: [
          _pantalla(),
          if (_generandoActa) const AvisoProcesando('Generando recepción…'),
        ],
      ),
    );
  }

  Widget _pantalla() {
    return DefaultTabController(
      length: 3,
      child: Scaffold(
        appBar: AppBar(
          title: Text('Recepción · ${widget.order.os}'),
          bottom: const TabBar(
            indicatorColor: AppColors.primary,
            indicatorWeight: 2.5,
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.textMuted,
            tabs: [
              Tab(text: 'Datos Vehículos'),
              Tab(text: 'Accesorios'),
              Tab(text: 'Fotos'),
            ],
          ),
        ),
        body: ListenableBuilder(
          listenable: _form,
          builder: (context, _) {
            return TabBarView(
              children: [
                VehicleDataTab(form: _form),
                AccessoriesTab(form: _form),
                PhotosTab(form: _form),
              ],
            );
          },
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Expanded(
                  child: ListenableBuilder(
                    listenable: _form,
                    builder: (context, _) => Text(
                      _form.cumpleMinimoFotos
                          ? '✓ ${_form.fotos.length} fotos · '
                                '${_form.accesoriosSeleccionados} accesorios'
                          : 'Faltan ${_form.fotosRestantes} fotos para '
                                'completar la recepción',
                      style: TextStyle(
                        color: _form.cumpleMinimoFotos
                            ? AppColors.accent
                            : Colors.black54,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ),
                ElevatedButton.icon(
                  // Si ya tiene recepción lo decide ConsultaRecepcion al
                  // enviar (ver EnvioRecepcion).
                  onPressed: _enviando || _ubicando ? null : _finish,
                  // El avance se ve en la ventana de envío.
                  icon: const Icon(Icons.check),
                  label: Text(
                    _ubicando
                        ? 'Ubicando…'
                        : _enviando
                        ? 'Enviando…'
                        : 'Finalizar recepción',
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

/// Ventana de envío: avance y estado de cada paso. No se puede cerrar mientras
/// envía. Devuelve el [ResultadoEnvio] si la recepción quedó registrada.
class _DialogoEnvio extends StatefulWidget {
  const _DialogoEnvio({
    required this.envio,
    required this.enviar,
    required this.os,
    required this.accesorios,
  });

  final EnvioRecepcion envio;
  final Future<ResultadoEnvio> Function() enviar;
  final String os;
  final int accesorios;

  @override
  State<_DialogoEnvio> createState() => _DialogoEnvioState();
}

class _DialogoEnvioState extends State<_DialogoEnvio> {
  ResultadoEnvio? _resultado;
  String? _error;

  @override
  void initState() {
    super.initState();
    _iniciar();
  }

  Future<void> _iniciar() async {
    try {
      final r = await widget.enviar();
      if (mounted) setState(() => _resultado = r);
    } on ApiException catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (e) {
      // Cualquier otro error (también TypeError/StateError): la ventana debe
      // poder cerrarse igual.
      if (mounted) setState(() => _error = 'Error inesperado: $e');
    }
  }

  bool get _terminado => _resultado != null || _error != null;

  @override
  Widget build(BuildContext context) {
    final resultado = _resultado;
    final error = _error;
    return PopScope(
      canPop: _terminado,
      child: ListenableBuilder(
        listenable: widget.envio,
        builder: (context, _) {
          final envio = widget.envio;
          return AlertDialog(
            title: Text(
              resultado != null && resultado.yaRegistrada
                  ? 'La OS ya tiene recepción'
                  : resultado != null
                  ? 'Recepción registrada'
                  : error != null
                  ? 'No se pudo registrar'
                  : 'Enviando recepción',
            ),
            content: SizedBox(
              width: 420,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'OS ${widget.os} · Accesorios: ${widget.accesorios}',
                      style: const TextStyle(color: Colors.black54),
                    ),
                    const SizedBox(height: 12),
                    TweenAnimationBuilder<double>(
                      tween: Tween(end: envio.avance),
                      duration: const Duration(milliseconds: 300),
                      builder: (context, valor, _) => LinearProgressIndicator(
                        value: valor,
                        minHeight: 6,
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final paso in envio.pasos) _FilaPaso(paso: paso),
                    if (resultado != null) ...[
                      const Divider(height: 20),
                      Text(
                        resultado.yaRegistrada
                            ? resultado.mensaje
                            : '${resultado.fotosOk}/${resultado.total} fotos · '
                                  '${resultado.mensaje}',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      for (final f in resultado.fallidas)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            'No se pudo enviar la foto ${f.secuencial}: '
                            '${f.motivo}',
                            style: const TextStyle(color: AppColors.editable),
                          ),
                        ),
                    ],
                    if (error != null) ...[
                      const Divider(height: 20),
                      Text(
                        error,
                        style: const TextStyle(
                          color: AppColors.editable,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
            actions: [
              if (resultado != null)
                ElevatedButton(
                  onPressed: () => Navigator.pop(context, resultado),
                  child: const Text('Aceptar'),
                ),
              if (error != null)
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Cerrar'),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Una fila de la ventana de envío: ícono animado según el estado.
class _FilaPaso extends StatelessWidget {
  const _FilaPaso({required this.paso});

  final PasoEnvio paso;

  @override
  Widget build(BuildContext context) {
    final Widget icono = switch (paso.estado) {
      EstadoPaso.espera => const Icon(
        Icons.radio_button_unchecked,
        size: 20,
        color: Colors.black26,
      ),
      EstadoPaso.enCurso => const SizedBox(
        width: 20,
        height: 20,
        child: CircularProgressIndicator(strokeWidth: 2.5),
      ),
      EstadoPaso.ok => const Icon(
        Icons.check_circle,
        size: 20,
        color: AppColors.accent,
      ),
      EstadoPaso.error => const Icon(
        Icons.error,
        size: 20,
        color: AppColors.editable,
      ),
    };
    final detalle = paso.detalle;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 250),
            child: KeyedSubtree(key: ValueKey(paso.estado), child: icono),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(paso.titulo),
                if (detalle != null)
                  Text(
                    detalle,
                    style: const TextStyle(fontSize: 12, color: Colors.black54),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
