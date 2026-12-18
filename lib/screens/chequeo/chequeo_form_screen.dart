import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/ubicacion.dart';
import '../../repositories/api_client.dart';
import '../../repositories/app_repositories.dart';
import '../../repositories/chequeo_mapper.dart';
import '../../repositories/taller_repository.dart';
import '../../models/workshop_models.dart';
import '../../state/chequeo_form_state.dart';
import '../../theme/app_theme.dart';
import '../../widgets/common.dart';
import '../../widgets/json_preview_dialog.dart';
import '../../widgets/photo_collection.dart';
import '../../widgets/respuesta_dialog.dart';

/// Lo que el formulario devuelve al listado cuando el chequeo se grabó.
class ResultadoChequeo {
  const ResultadoChequeo({
    required this.estado,
    required this.respuesta,
    this.ots = const [],
  });

  /// Estado elegido en el combo de Ordenes ("FINALIZADO", "ASIGNADO"…); con
  /// varias O/T de estados distintos, separados por coma.
  final String estado;

  /// Respuesta de `Grabatrabajos` tal cual (una línea por O/T si son varias).
  final String respuesta;

  /// O/Trabajo grabadas.
  final List<String> ots;

  /// Solo FINALIZADO saca la O/T de la consulta, así que solo ese se verifica
  /// volviendo a consultar; con otro estado se muestra el mensaje del servidor.
  bool get finalizado => estado.trim().toUpperCase() == 'FINALIZADO';

  /// Mensaje del servidor para el usuario: el `mensaje` de la respuesta
  /// (`{"results":{"results":[{"id":…,"mensaje":"…"}]}}`) o el texto tal cual.
  String get mensaje {
    final m = RegExp(r'"mensaje"\s*:\s*"([^"]*)"').firstMatch(respuesta);
    final texto = (m?.group(1) ?? respuesta).trim();
    return texto.isEmpty ? 'Chequeo grabado.' : texto;
  }
}

/// Formulario de chequeo con panel superior (Datos Generales + Motivos con
/// % de avance) y 7 pestañas: Vehículo, Cliente, Dispositivo, Ordenes,
/// Servicios, Imagen, Motivo. Al grabar se cierra con un [ResultadoChequeo].
class ChequeoFormScreen extends StatefulWidget {
  const ChequeoFormScreen({
    super.key,
    required this.workOrder,
    required this.conNovedad,
    this.ordenes,
    this.leerUbicacion,
    this.recargarOts,
  });

  final WorkOrder workOrder;
  final bool conNovedad;

  /// Todas las O/Trabajo de la OS en la lista del técnico: se chequean juntas.
  final List<WorkOrder>? ordenes;

  /// GPS del equipo; solo las pruebas lo reemplazan.
  final Future<Coordenadas> Function()? leerUbicacion;

  /// Repite la consulta del listado para tomar el técnico actual al grabar.
  final Future<List<WorkOrder>> Function()? recargarOts;

  @override
  State<ChequeoFormScreen> createState() => _ChequeoFormScreenState();
}

class _ChequeoFormScreenState extends State<ChequeoFormScreen> {
  late final ChequeoFormState _form = ChequeoFormState(
    workOrder: widget.workOrder,
    conNovedad: widget.conNovedad,
    ordenes: widget.ordenes,
    leerUbicacion: widget.leerUbicacion,
    recargarOts: widget.recargarOts,
  );
  String? _motivoSel; // código del catálogo de Motivo
  final _comentarioMotivoCtrl = TextEditingController(); // va en `id2`

  @override
  void initState() {
    super.initState();
    _form.cargar(); // pestañas desde ConsultaOrdenes y catálogos
    _form.leerUbicacion(); // GPS: pide el permiso al abrir
  }

  @override
  void dispose() {
    _comentarioMotivoCtrl.dispose();
    _form.dispose();
    super.dispose();
  }

  Future<void> _agregarFotos() async {
    if (_enviando) return; // no tocar las fotos mientras se suben
    final picked = await pickPhotos(context, allowMultiple: true);
    if (picked.isEmpty || !mounted) return;
    _form.fotos.addAll(picked);
    _form.notify();
  }

  /// Hay un envío en curso: bloquea botones, la edición de fotos y Atrás.
  bool _enviando = false;

  /// El envío en curso es Grabatrabajos (espera hasta 120 s).
  bool _grabandoChequeo = false;

  /// Paso en curso para el aviso que bloquea la pantalla ("Leyendo
  /// ubicación…", "Grabando motivo…"); `null` = sin aviso (p. ej. mientras
  /// se ve la vista previa).
  String? _procesando;

  /// Corre [accion] mostrando el aviso [texto] y lo quita al terminar.
  Future<T> _conAviso<T>(String texto, Future<T> Function() accion) async {
    setState(() => _procesando = texto);
    try {
      return await accion();
    } finally {
      if (mounted) setState(() => _procesando = null);
    }
  }

  /// Marca [_enviando] mientras corre [accion] y lo libera siempre, aunque
  /// falle con un error que no sea del API (el botón no queda trabado).
  Future<void> _ocupado(
    Future<void> Function() accion, {
    bool chequeo = false,
  }) async {
    setState(() {
      _enviando = true;
      _grabandoChequeo = chequeo;
    });
    try {
      await accion();
    } finally {
      if (mounted) {
        setState(() {
          _enviando = false;
          _grabandoChequeo = false;
        });
      }
    }
  }

  void _aviso(String texto, {bool ok = false}) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        backgroundColor: ok ? AppColors.accent : AppColors.editable,
        content: Text(texto),
      ),
    );
  }

  /// Motivo › Enviar (`GET /GrabaIncidencia`), como Android
  /// `Graba_incidencia(código del combo, texto, orden id de Netsuite,
  /// usuario, latitude, longitude, 0)`; en `id2` va el Comentario escrito.
  /// Lee el GPS, muestra la consulta y la envía con *Enviar*.
  Future<void> _enviarMotivo() async {
    final motivo = _form.catalogoMotivo
        .where((n) => n.codigo == _motivoSel)
        .firstOrNull;
    if (motivo == null || motivo.descripcion == 'Ninguna') {
      _aviso('Selecciona un motivo para enviar.');
      return;
    }
    final comentario = _comentarioMotivoCtrl.text.trim();
    if (comentario.isEmpty) {
      _aviso('Escribe el comentario del motivo.');
      return;
    }
    await _ocupado(() async {
      await _conAviso('Leyendo ubicación…', _form.leerUbicacion);
      if (!mounted) return;
      final s = Repositories.session;
      final query = ChequeoMapper.grabaIncidencia(
        novedad: motivo,
        observacion: comentario,
        w: widget.workOrder,
        usuarioNet: s?.usuarioNet ?? '',
        subsidiaria: s?.subsidiaria.codigo ?? '',
        latitud: _form.latitud,
        longitud: _form.longitud,
      );
      final res = await _enviarConVistaPrevia(
        json: query,
        metodo: 'GET /GrabaIncidencia',
        aviso: 'Grabando motivo…',
        enviar: () => Repositories.taller.grabarIncidencia(query),
      );
      if (res == null || !mounted) return;
      if (res) {
        _form.addMotivo(motivo.descripcion);
        _comentarioMotivoCtrl.clear();
      }
      _aviso(
        res
            ? 'Motivo "${motivo.descripcion}" guardado.'
            : 'No se guardó el motivo.',
        ok: res,
      );
    });
  }

  /// Imagen › Enviar fotos: cada foto pendiente por
  /// `POST /ImagentoServer` con `origen` "CHE" (Android
  /// `setImagenUsuario(orden, usuario, base64, "CHE")`) y luego
  /// `GET /EnviarEmailFoto`. Las fotos ya subidas no se reenvían. Mientras se
  /// suben, la lista de fotos queda de solo lectura.
  Future<void> _enviarFotos() async {
    if (_form.fotos.isEmpty) {
      _aviso('Toma al menos una foto.');
      return;
    }
    await _ocupado(() async {
      await _conAviso('Leyendo ubicación…', _form.leerUbicacion);
      if (!mounted) return;
      final s = Repositories.session;
      final w = widget.workOrder;
      // UsuarioNet, como GrabaIncidencia.
      final usuario = s?.usuarioNet ?? '';
      final subsidiaria = s?.subsidiaria.codigo ?? ''; // la elegida en el login
      // Las fotos mismas (no sus índices) y su número para mostrar.
      final pendientes = [
        for (final (i, f) in _form.fotos.indexed)
          if (!f.enviada) (numero: i + 1, foto: f),
      ];
      final correo = ChequeoMapper.emailFoto(
        w: w,
        usuario: usuario,
        subsidiaria: subsidiaria,
        latitud: _form.latitud,
        longitud: _form.longitud,
      );
      final res = await _enviarConVistaPrevia(
        json: {
          'POST /ImagentoServer (${pendientes.length} foto(s))': {
            'orden': w.idOrdenServicio,
            'usuario': usuario,
            // La imagen sí va en base64; aquí solo su inicio y largo para no
            // llenar la pantalla.
            'archivobit': [
              for (final p in pendientes)
                'foto ${p.numero}: ${p.foto.base64.characters.take(40)}… '
                    '(${p.foto.base64.length} caracteres, se envía completa)',
            ].join(', '),
            'origen': ChequeoMapper.origenFotos,
            'subsidiaria': subsidiaria,
          },
          'GET /EnviarEmailFoto': correo,
        },
        metodo: 'Fotos del chequeo',
        aviso: 'Subiendo fotos…',
        enviar: () async {
          for (final p in pendientes) {
            if (kDebugMode) {
              debugPrint(
                '[ImagentoServer] foto ${p.numero}: archivobit de '
                '${p.foto.base64.length} caracteres',
              );
            }
            await Repositories.taller.enviarFotoChequeo(
              orden: w.idOrdenServicio,
              usuario: usuario,
              subsidiaria: subsidiaria,
              base64: p.foto.base64,
            );
            p.foto.enviada = true;
            if (mounted) _form.notify();
          }
          final texto = await Repositories.taller.enviarEmailFoto(correo);
          return 'Fotos subidas: ${pendientes.length}\n'
              'EnviarEmailFoto: $texto';
        },
      );
      if (res == null || !mounted) return;
      _aviso(
        res ? 'Fotos enviadas.' : 'No se enviaron todas las fotos.',
        ok: res,
      );
    });
  }

  /// Muestra [json], lo envía con *Enviar* y muestra la respuesta. `null` si
  /// se canceló; si no, si salió bien. Un error que no sea del API también
  /// se muestra como fallo (no se pierde en silencio).
  Future<bool?> _enviarConVistaPrevia({
    required Object json,
    required String metodo,
    required Future<String> Function() enviar,
    String aviso = 'Enviando…',
    bool auditar = true,
  }) async {
    final ok = await JsonPreviewDialog.mostrar(
      context,
      JsonPreviewDialog(
        json: JsonPreviewDialog.formatear(json),
        subtitulo: '$metodo · todavía no se ha enviado',
        aviso: _form.errorUbicacion,
      ),
    );
    if (ok != true || !mounted) return null;
    var exito = true;
    String texto;
    try {
      texto = await _conAviso(aviso, enviar);
      if (auditar) {
        unawaited(
          Repositories.taller.actualizarOrden(
            EventoOrden.chequeo,
            ordenId: widget.workOrder.idOrdenServicio,
            orden: widget.workOrder.os,
          ),
        );
      }
    } on ApiException catch (e) {
      exito = false;
      texto = RespuestaDialog.deError(e);
    } on Exception catch (e) {
      exito = false;
      texto = 'Error inesperado: $e';
    }
    if (!mounted) return null;
    if (exito) _ultimaRespuesta = texto;
    await RespuestaDialog.mostrar(
      context,
      RespuestaDialog(
        metodo: '$metodo · ${widget.workOrder.os}',
        ok: exito,
        texto: texto,
      ),
    );
    return exito;
  }

  /// Respuesta del último envío que salió bien (para el listado).
  String _ultimaRespuesta = '';

  /// Finalizar chequeo: valida los "Datos Correctos", lee el GPS, muestra el
  /// JSON de `POST /Grabatrabajos` y solo lo envía con *Enviar*. Luego muestra
  /// la respuesta del servidor (lo que falta va vacío; con la respuesta se ve
  /// qué completar).
  Future<void> _finalizar() async {
    final falta = _form.faltaParaFinalizar;
    if (falta != null) {
      _aviso(falta);
      return;
    }
    if (!_form.puedeGrabar) {
      final faltan = <String>[
        if (!_form.vehiculoDatosCorrectos) 'Vehículo',
        if (!_form.clienteDatosCorrectos) 'Cliente',
      ];
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.editable,
          content: Text(
            'Confirma "Datos Correctos" en: ${faltan.join(', ')} antes de grabar.',
          ),
        ),
      );
      return;
    }
    final sinDispositivo = _form.otsSinDispositivo;
    if (sinDispositivo.isNotEmpty) {
      _aviso(
        'Asigna el dispositivo (pestaña Dispositivo, "Datos Correctos") de: '
        '${sinDispositivo.join(', ')}.',
      );
      return;
    }
    final sinSubir = _form.fotosSinSubir;
    if (sinSubir > 0 && !await _confirmarFotosSinSubir(sinSubir)) return;
    if (!mounted) return;
    var ok = false;
    await _ocupado(chequeo: true, () async {
      // El técnico de cada O/T al momento de grabar; sin técnico no se envía.
      final List<String> sinTecnico;
      try {
        sinTecnico = await _conAviso(
          'Verificando técnico asignado…',
          _form.refrescarTecnicos,
        );
      } on ApiException catch (e) {
        if (mounted) {
          _aviso('No se pudo verificar el técnico asignado. ${e.message}');
        }
        return;
      }
      if (!mounted) return;
      if (sinTecnico.isNotEmpty) {
        await _avisoSinTecnico(sinTecnico);
        return;
      }
      // Ubicación al momento de finalizar (como Android: latitude/longitude).
      await _conAviso('Leyendo ubicación…', _form.leerUbicacion);
      if (!mounted) return;
      final pendientes = _form.pendientes;
      final dtos = [for (final o in pendientes) _form.dto(o)];
      if (kDebugMode) debugPrint('[Grabatrabajos] ${jsonEncode(dtos)}');
      ok =
          await _enviarConVistaPrevia(
            json: dtos.length == 1 ? dtos.single : dtos,
            metodo: 'POST /Grabatrabajos',
            aviso: 'Actualizando, por favor espere…',
            enviar: () => _grabarOts(pendientes, dtos),
            // Finalizar no envía ActualizarOrden (desactivado).
            auditar: false,
          ) ??
          false;
    });
    // Vuelve al listado con los estados y la respuesta: el listado verifica
    // (FINALIZADO) o muestra el mensaje del servidor (otro estado).
    if (ok && mounted) {
      final estados = {for (final o in _form.ots) o.estado?.descripcion ?? ''};
      Navigator.pop(
        context,
        ResultadoChequeo(
          estado: estados.length == 1 ? estados.single : estados.join(', '),
          respuesta: _ultimaRespuesta,
          ots: [for (final o in _form.ots) o.workOrder.ot],
        ),
      );
    }
  }

  /// Un Grabatrabajos por O/Trabajo, en orden. Si una falla se corta ahí; las
  /// ya grabadas quedan marcadas y no se reenvían al volver a Finalizar.
  Future<String> _grabarOts(
    List<ChequeoOt> ots,
    List<Map<String, String>> dtos,
  ) async {
    final varias = _form.ots.length > 1;
    final respuestas = <String>[];
    for (var i = 0; i < ots.length; i++) {
      final ot = ots[i].workOrder.ot;
      try {
        final r = await Repositories.taller.guardarChequeo(dtos[i]);
        ots[i].grabada = true;
        respuestas.add(varias ? '$ot: $r' : r);
      } on ApiException catch (e) {
        if (!varias) rethrow;
        throw ApiException(
          '$ot: ${e.message}',
          statusCode: e.statusCode,
          serverMessage: e.serverMessage,
          sinEnviar: e.sinEnviar,
          cuerpo: e.cuerpo,
        );
      }
    }
    return respuestas.join('\n');
  }

  Future<void> _avisoSinTecnico(List<String> ots) {
    return showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.person_off, color: AppColors.editable),
            SizedBox(width: 8),
            Expanded(child: Text('Sin técnico asignado')),
          ],
        ),
        content: Text(
          '${ots.length == 1 ? 'La O/Trabajo' : 'Las O/Trabajo'} '
          '${ots.join(', ')} no ${ots.length == 1 ? 'tiene' : 'tienen'} '
          'técnico asignado, por eso no se grabó el chequeo.\n\n'
          'Asígnale un técnico en Asignación y vuelve a Finalizar.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Aceptar'),
          ),
        ],
      ),
    );
  }

  /// `true` = finalizar igual aunque haya [n] foto(s) sin subir.
  Future<bool> _confirmarFotosSinSubir(int n) async {
    final seguir = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Fotos sin subir'),
        content: Text(
          'Hay $n foto(s) que todavía no se enviaron. Ve a la pestaña Imagen '
          'y pulsa "Enviar fotos", o finaliza sin ellas.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Volver'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Finalizar sin ellas'),
          ),
        ],
      ),
    );
    return seguir == true;
  }

  /// Contenido de las pestañas (debajo va el aviso de proceso en curso).
  Widget _cuerpo() {
    return Column(
      children: [
        if (_form.cargando) const LinearProgressIndicator(minHeight: 3),
        if (_form.error != null) _avisoError(),
        _panelSuperior(),
        Expanded(
          child: TabBarView(
            children: [
              _tabVehiculo(),
              _tabCliente(),
              _tabDispositivo(),
              _tabOrdenes(),
              _tabServicios(),
              _tabImagen(),
              _tabMotivo(),
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    // Sin Atrás durante un envío: Grabatrabajos tarda hasta 2 min y salir
    // deja sin saber si se grabó (riesgo de grabar dos veces).
    return PopScope(
      canPop: !_enviando,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _aviso('Espera a que termine el envío.');
      },
      child: DefaultTabController(
        length: 7,
        child: Scaffold(
          appBar: AppBar(
            title: Text('Chequeo · ${widget.workOrder.os}'),
            bottom: const TabBar(
              isScrollable: true,
              indicatorColor: AppColors.primary,
              labelColor: AppColors.primary,
              unselectedLabelColor: AppColors.textMuted,
              tabs: [
                Tab(text: 'Vehículo'),
                Tab(text: 'Cliente'),
                Tab(text: 'Dispositivo'),
                Tab(text: 'Ordenes'),
                Tab(text: 'Servicios'),
                Tab(text: 'Imagen'),
                Tab(text: 'Motivo'),
              ],
            ),
          ),
          body: ListenableBuilder(
            listenable: _form,
            builder: (context, _) {
              final procesando = _procesando;
              return Stack(
                children: [
                  _cuerpo(),
                  if (procesando != null) AvisoProcesando(procesando),
                ],
              );
            },
          ),
          // Sin los datos de vehículo y cliente el botón queda deshabilitado y
          // dice por qué.
          bottomNavigationBar: SafeArea(
            child: ListenableBuilder(
              listenable: _form,
              builder: (context, _) {
                final falta = _form.faltaParaFinalizar;
                return Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (falta != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(
                            falta,
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppColors.editable,
                              fontSize: 12.5,
                            ),
                          ),
                        ),
                      ElevatedButton.icon(
                        onPressed: _enviando || falta != null
                            ? null
                            : _finalizar,
                        icon: const Icon(Icons.check),
                        label: Text(
                          _grabandoChequeo
                              ? 'Enviando…'
                              : _enviando
                              ? 'Enviando…'
                              : 'Finalizar chequeo',
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }

  /// Error del API al cargar las pestañas, con Reintentar.
  Widget _avisoError() {
    return Container(
      width: double.infinity,
      color: AppColors.editable.withValues(alpha: 0.1),
      padding: const EdgeInsets.fromLTRB(12, 4, 4, 4),
      child: Row(
        children: [
          Expanded(
            child: Text(
              _form.error!,
              style: const TextStyle(color: AppColors.editable, fontSize: 12.5),
            ),
          ),
          TextButton(onPressed: _form.cargar, child: const Text('Reintentar')),
        ],
      ),
    );
  }

  // --- Panel superior: Datos Generales + Motivos con % de avance ---
  Widget _panelSuperior() {
    final order = _form.order;
    return Container(
      color: AppColors.sectionBg,
      padding: const EdgeInsets.all(10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Datos generales',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.slate,
                          fontSize: 12.5,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Agregar fotos',
                      visualDensity: VisualDensity.compact,
                      onPressed: _enviando ? null : _agregarFotos,
                      icon: const Icon(
                        Icons.add_a_photo_outlined,
                        color: AppColors.steel,
                        size: 20,
                      ),
                    ),
                  ],
                ),
                _mini('Orden Servicio', order.os),
                _mini('Contacto', order.client.name),
                _mini('Producto', widget.workOrder.productos),
                _mini('Comentario', widget.workOrder.comentario),
                _mini('Concesionario', widget.workOrder.concesionario),
                _mini('Latitud', _ubicacion(_form.latitud)),
                _mini('Longitud', _ubicacion(_form.longitud)),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Motivos',
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.slate,
                    fontSize: 12.5,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _form.motivos.isEmpty ? 'Ninguna' : _form.motivos.join(', '),
                  style: const TextStyle(fontSize: 12),
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: _form.avance / 100,
                  minHeight: 14,
                  backgroundColor: AppColors.inactive,
                  color: AppColors.steel,
                ),
                const SizedBox(height: 2),
                Text(
                  '${_form.avance}%',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Valor del GPS para el panel: leyendo, sin permiso/señal o el dato.
  String _ubicacion(String v) => v.isNotEmpty
      ? v
      : _form.leyendoUbicacion
      ? 'Leyendo GPS…'
      : 'Sin ubicación';

  Widget _mini(String k, String v) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 1),
    child: Text(
      '$k: $v',
      style: const TextStyle(fontSize: 11, color: Colors.black87),
    ),
  );

  // --- Pestaña Vehículo ---
  Widget _tabVehiculo() {
    final v = _form.order.vehicle;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const SectionHeader('Vehículo'),
        ReadOnlyField(label: 'Id Vehículo', value: v.resumen),
        ReadOnlyField(label: 'Motor', value: v.motor),
        ReadOnlyField(label: 'Placa', value: v.placa),
        ReadOnlyField(label: 'Chasis', value: v.chasis),
        ReadOnlyField(label: 'Marca', value: v.marca),
        ReadOnlyField(label: 'Modelo', value: v.modelo),
        ReadOnlyField(label: 'Color', value: v.color),
        _toggle(
          'Datos Correctos',
          _form.vehiculoDatosCorrectos,
          _form.setVehiculoCorrecto,
        ),
      ],
    );
  }

  // --- Pestaña Cliente ---
  Widget _tabCliente() {
    final c = _form.order.client;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const SectionHeader('Cliente'),
        ReadOnlyField(label: 'Cliente', value: c.ruc),
        ReadOnlyField(label: 'Nombre', value: c.name),
        ReadOnlyField(label: 'Dirección', value: c.direccion),
        ReadOnlyField(label: 'Teléfono', value: c.telefono),
        _toggle(
          'Datos Correctos',
          _form.clienteDatosCorrectos,
          _form.setClienteCorrecto,
        ),
      ],
    );
  }

  // --- Pestaña Dispositivo ---
  /// Se elige la Orden ("Seleccione" al inicio); su dispositivo se muestra,
  /// sus datos se ven si es LOJ o MON y el switch "Datos Correctos" asigna
  /// el dispositivo a la orden.
  Widget _tabDispositivo() {
    final d = _form.dispositivo;
    final regla = _form.reglaDispositivo;
    final asignado = _form.dispositivoAsignado;
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const SectionHeader('Dispositivo'),
        // Se elige la Orden; su dispositivo (opción 2) solo se muestra. Las
        // O/T sin dispositivo no aparecen.
        if (_form.ordenesConDispositivo.isEmpty)
          ReadOnlyField(
            label: 'Dispositivo',
            value: _form.cargando ? '' : 'Sin dispositivo',
          )
        else ...[
          _comboSeleccione(
            'Orden',
            _form.ordenDispositivo?.workOrder.ot,
            [for (final o in _form.ordenesConDispositivo) o.workOrder.ot],
            _form.elegirOrdenDispositivo,
          ),
          ReadOnlyField(
            label: 'Dispositivo',
            value: _form.dispositivoSel?.descripcion ?? '',
          ),
        ],
        if (_form.muestraDatosDispositivo) ...[
          if (d.noParametrizado)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 6),
              child: Text(
                'Dispositivo no parametrizado',
                style: TextStyle(
                  color: AppColors.editable,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          // Estado: visible y editable según la acción de la O/T (Android).
          if (!d.esLoJack && !d.esRastreo || regla.estadoVisible)
            _dropdown(
              'Estado',
              _form.estadoDispositivo,
              [for (final e in _form.estadosDispositivo) e.descripcion],
              _form.setEstadoDispositivo,
              enabled: !d.esLoJack && !d.esRastreo || regla.estadoEditable,
            ),
          // Tipo 001 (LoJack): Activación, Number Box y Ubicación; nada de
          // Vid/Ip/Sim/Servidor/Firmware/Script/APN.
          if (d.esLoJack) ...[
            ReadOnlyField(label: 'Activación', value: d.activacion),
            ReadOnlyField(label: 'Number Box', value: d.serie),
            _campoUbicacion(enabled: !asignado),
          ] else ...[
            ReadOnlyField(label: 'Serie', value: d.serie),
            ReadOnlyField(label: 'Unidad', value: d.unidad),
            ReadOnlyField(label: 'Modelo', value: d.modelo),
            // PENDIENTE: Vid/Ip se editan (acción 011, como Android), pero
            // Grabatrabajos no tiene campos para ellos y no se envían.
            if (d.esRastreo && regla.vidIpEditables) ...[
              _campoEditable('Vid', _form.vid, (v) => _form.vid = v),
              _campoEditable('Ip', _form.ip, (v) => _form.ip = v),
            ] else ...[
              ReadOnlyField(label: 'Vid', value: d.vid),
              ReadOnlyField(label: 'Ip', value: d.ip),
            ],
            ReadOnlyField(label: 'Sim Card', value: d.simCard),
            _campoUbicacion(enabled: !asignado),
            ReadOnlyField(label: 'Servidor', value: d.servidor),
            ReadOnlyField(label: 'Firmware', value: d.firmware),
            ReadOnlyField(label: 'Script', value: d.script),
            ReadOnlyField(label: 'APN', value: d.apn),
          ],
        ],
        // Android `SwDispositivo`: bloqueado si no está parametrizado.
        if (_form.dispositivoSel != null)
          _toggle(
            'Datos Correctos',
            asignado,
            _form.muestraDatosDispositivo && d.noParametrizado
                ? null
                : _asignarDispositivo,
          ),
      ],
    );
  }

  /// Switch "Datos Correctos" de Dispositivo: valida como Android y asigna
  /// el dispositivo a la orden (sin ventana de confirmación, que el original
  /// no tenía); apagarlo quita la asignación.
  void _asignarDispositivo(bool v) {
    if (!v) {
      _form.quitarDispositivo();
      return;
    }
    final falta = _form.faltaParaAsignar;
    if (falta != null) {
      _aviso(falta);
      return;
    }
    _form.asignarDispositivo();
  }

  /// Combo con "Seleccione" (valor `null`), como los de Android.
  Widget _comboSeleccione(
    String label,
    String? value,
    List<String> items,
    ValueChanged<String?> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: const TextStyle(color: Colors.black54, fontSize: 13),
            ),
          ),
          Expanded(
            child: DropdownButtonFormField<String?>(
              key: ValueKey('$label·$value·${items.length}'),
              initialValue: items.contains(value) ? value : null,
              isExpanded: true,
              isDense: true,
              style: const TextStyle(fontSize: 13, color: Colors.black87),
              items: [
                const DropdownMenuItem<String?>(child: Text('Seleccione')),
                for (final i in items)
                  DropdownMenuItem<String?>(value: i, child: Text(i)),
              ],
              onChanged: _enviando ? null : onChanged,
            ),
          ),
        ],
      ),
    );
  }

  // --- Pestaña Ordenes ---
  /// Todas las O/Trabajo de la OS, una debajo de otra y separadas por una
  /// línea; cada una con su Estado y Comentario.
  Widget _tabOrdenes() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const SectionHeader('Chequeo de Ordenes'),
        for (final (i, o) in _form.ots.indexed) ...[
          if (i > 0) const Divider(height: 28, thickness: 1),
          ..._ordenOt(o),
        ],
      ],
    );
  }

  List<Widget> _ordenOt(ChequeoOt o) {
    final w = o.workOrder;
    final t = _form.trabajoDe(w.ot); // ConsultaOrdenes 2 (null mientras carga)
    return [
      ReadOnlyField(label: 'Orden Trabajo', value: w.ot),
      ReadOnlyField(
        label: 'Producto',
        value: t == null || t.producto.isEmpty ? w.productos : t.producto,
      ),
      ReadOnlyField(label: 'Tipo Trabajo', value: w.tipoTrabajo),
      ReadOnlyField(label: 'Concesionario', value: w.concesionario),
      ReadOnlyField(label: 'Comentario O/T', value: w.comentario),
      ReadOnlyField(
        label: 'Dispositivo',
        value: o.dispositivoAsignado
            ? o.dispositivoSel?.descripcion ?? ''
            : t?.dispositivo ?? '',
      ),
      _dropdown('Estado', o.estado?.descripcion ?? '', [
        for (final e in _form.estadosOrden) e.descripcion,
      ], (v) => _form.setEstadoOrden(v, o)),
      Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: TextFormField(
          key: ValueKey('comentario·${w.ot}'), // el de cada O/T
          initialValue: o.comentario,
          maxLines: 2,
          maxLength: 200,
          onChanged: (v) => _form.setComentarioOrden(v, o),
          decoration: const InputDecoration(labelText: 'Comentario'),
        ),
      ),
    ];
  }

  // --- Pestaña Servicios (grid Sí/No) ---
  Widget _tabServicios() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const SectionHeader('Servicios'),
        if (_form.servicios.isEmpty && !_form.cargando)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Sin servicios para esta orden.',
              style: TextStyle(color: Colors.black38),
            ),
          ),
        for (final s in _form.servicios)
          Card(
            margin: const EdgeInsets.only(bottom: 8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Row(
                children: [
                  RadioGroup<bool>(
                    groupValue: s.selected,
                    onChanged: (v) => _form.toggleServicio(s, v ?? false),
                    child: const Row(
                      children: [
                        Radio<bool>(value: true),
                        Text('Sí'),
                        Radio<bool>(value: false),
                        Text('No'),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      s.name,
                      style: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  // --- Pestaña Imagen ---
  Widget _tabImagen() {
    return ListView(
      children: [
        PhotoCollectionField(
          items: _form.fotos,
          onChanged: _form.notify,
          title: 'Imagen',
          captionLabel: 'Comentario',
          readOnly: _enviando, // no borrar ni agregar mientras se suben
        ),
        Padding(
          padding: const EdgeInsets.all(12),
          child: ElevatedButton.icon(
            onPressed: _enviando ? null : _enviarFotos,
            icon: const Icon(Icons.cloud_upload_outlined, size: 18),
            label: Text(_textoEnviarFotos()),
          ),
        ),
      ],
    );
  }

  String _textoEnviarFotos() {
    final pendientes = _form.fotos.where((f) => !f.enviada).length;
    if (_form.fotos.isNotEmpty && pendientes == 0) {
      return 'Fotos subidas · reenviar correo';
    }
    return 'Enviar fotos ($pendientes)';
  }

  // --- Pestaña Motivo (grid) ---
  Widget _tabMotivo() {
    return ListView(
      padding: const EdgeInsets.all(12),
      children: [
        const SectionHeader('Motivo'),
        // Solo falló el catálogo: se reintenta solo él (sin recargar todo).
        if (_form.errorCatalogo != null)
          Row(
            children: [
              Expanded(
                child: Text(
                  _form.errorCatalogo!,
                  style: const TextStyle(
                    color: AppColors.editable,
                    fontSize: 12.5,
                  ),
                ),
              ),
              TextButton(
                onPressed: _form.cargarCatalogoMotivo,
                child: const Text('Reintentar'),
              ),
            ],
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: DropdownButtonFormField<String>(
                initialValue: _motivoSel,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: _form.catalogoMotivo.isEmpty && _form.cargando
                      ? 'Motivo (cargando…)'
                      : 'Motivo',
                ),
                items: [
                  for (final m in _form.catalogoMotivo)
                    DropdownMenuItem(
                      value: m.codigo,
                      child: Text(m.descripcion),
                    ),
                ],
                onChanged: (v) => setState(() => _motivoSel = v),
              ),
            ),
            const SizedBox(width: 8),
            ElevatedButton.icon(
              onPressed: _enviando ? null : _enviarMotivo,
              icon: const Icon(Icons.send, size: 18),
              label: const Text('Enviar'),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: TextField(
            controller: _comentarioMotivoCtrl,
            maxLines: 2,
            maxLength: 200,
            decoration: const InputDecoration(labelText: 'Comentario'),
          ),
        ),
        if (_form.motivos.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text(
              'Sin motivos registrados.',
              style: TextStyle(color: Colors.black38),
            ),
          )
        else
          for (final m in _form.motivos)
            Card(
              child: ListTile(
                dense: true,
                title: Text(m, style: const TextStyle(fontSize: 13)),
                trailing: IconButton(
                  icon: const Icon(
                    Icons.delete_outline,
                    color: AppColors.editable,
                  ),
                  onPressed: () => _form.removeMotivo(m),
                ),
              ),
            ),
        // Historial de la orden (ConsultarIncidencias).
        const SectionHeader('Historial de incidencias'),
        if (_form.incidencias.isEmpty)
          Padding(
            padding: const EdgeInsets.all(16),
            child: Text(
              _form.cargando
                  ? 'Cargando…'
                  : _form.incidenciasSinDetalle
                  ? 'La orden tiene incidencias, pero el servicio no '
                        'envía el detalle.'
                  : 'Sin incidencias registradas.',
              style: const TextStyle(color: Colors.black38),
            ),
          )
        else
          for (final i in _form.incidencias)
            Card(
              child: ListTile(
                dense: true,
                leading: const Icon(Icons.history, size: 18),
                title: Text(i, style: const TextStyle(fontSize: 13)),
              ),
            ),
      ],
    );
  }

  // --- Helpers ---
  /// [onChanged] `null` deja el switch bloqueado.
  Widget _toggle(String label, bool value, ValueChanged<bool>? onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: const TextStyle(color: Colors.black54, fontSize: 13),
            ),
          ),
          Switch(value: value, onChanged: onChanged),
          Text(
            value ? 'SÍ' : 'NO',
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
      ),
    );
  }

  /// Campo de texto con etiqueta a la izquierda (como [ReadOnlyField]); la
  /// clave lo recrea con el valor del API cada vez que se cargan datos.
  /// La escribe el técnico (solo números) y va en `ubicacion` de
  /// Grabatrabajos.
  /// Bloqueada una vez asignado el dispositivo (como Android).
  Widget _campoUbicacion({bool enabled = true}) => _campoEditable(
    'Ubicación',
    _form.ubicacion,
    (v) => _form.ubicacion = v,
    numerico: true,
    enabled: enabled,
  );

  Widget _campoEditable(
    String label,
    String value,
    ValueChanged<String> onChanged, {
    bool numerico = false,
    bool enabled = true,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: const TextStyle(color: Colors.black54, fontSize: 13),
            ),
          ),
          Expanded(
            child: TextFormField(
              // Cambia cada vez que llegan datos del API (otro dispositivo o
              // Reintentar): el campo muestra el valor que se va a enviar.
              key: ValueKey('$label·${_form.revisionEditables}'),
              initialValue: value,
              enabled: enabled,
              keyboardType: numerico ? TextInputType.number : null,
              inputFormatters: numerico
                  ? [FilteringTextInputFormatter.digitsOnly]
                  : null,
              style: const TextStyle(fontSize: 13),
              decoration: const InputDecoration(isDense: true),
              onChanged: onChanged,
            ),
          ),
        ],
      ),
    );
  }

  Widget _dropdown(
    String label,
    String value,
    List<String> items,
    ValueChanged<String> onChanged, {
    bool enabled = true,
  }) {
    // Catálogo aún sin cargar (o vacío en el API): solo lectura.
    if (!items.contains(value)) {
      return ReadOnlyField(label: label, value: value);
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          SizedBox(
            width: 140,
            child: Text(
              label,
              style: const TextStyle(color: Colors.black54, fontSize: 13),
            ),
          ),
          Expanded(
            child: DropdownButtonFormField<String>(
              key: ValueKey('$label·$value·${items.length}'),
              initialValue: value,
              isExpanded: true,
              isDense: true,
              style: const TextStyle(fontSize: 13, color: Colors.black87),
              items: [
                for (final i in items)
                  DropdownMenuItem(value: i, child: Text(i)),
              ],
              onChanged: enabled ? (v) => onChanged(v!) : null,
            ),
          ),
        ],
      ),
    );
  }
}
