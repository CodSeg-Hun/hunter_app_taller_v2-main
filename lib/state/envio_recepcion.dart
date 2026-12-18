import 'dart:async';

import 'package:flutter/foundation.dart';

import '../models/photo_item.dart';
import '../models/session_models.dart';
import '../repositories/api_client.dart';
import '../repositories/taller_repository.dart';
import 'reception_form.dart';

/// Estado de un paso de la ventana de envío.
enum EstadoPaso { espera, enCurso, ok, error }

/// Un paso visible del envío: "Foto 2 de 3", "Guardando recepción".
class PasoEnvio {
  PasoEnvio(this.titulo, {this.estado = EstadoPaso.espera, this.detalle});

  final String titulo;
  EstadoPaso estado;

  /// Motivo del error o nota ("Ya enviada").
  String? detalle;
}

/// Foto que respondió con error.
typedef FotoFallida = ({int secuencial, String motivo});

/// Resultado de un envío en el que la recepción quedó registrada.
class ResultadoEnvio {
  const ResultadoEnvio({
    required this.mensaje,
    required this.fotosOk,
    required this.total,
    required this.fallidas,
    this.yaRegistrada = false,
  });

  /// Respuesta de `GuardaRecepcionNuevo`, o el motivo si no se envió.
  final String mensaje;
  final int fotosOk;
  final int total;
  final List<FotoFallida> fallidas;

  /// La OS ya tenía recepción al prevalidar: no se envió nada.
  final bool yaRegistrada;
}

/// Envío de la recepción en línea: el usuario espera viendo [pasos] y [avance].
///
/// Para no duplicar la recepción (el servidor graba aunque responda 500) se
/// apoya en `ConsultaRecepcion`, donde una OS recepcionada deja de aparecer:
/// - Antes de enviar se **prevalida**: si la OS ya no aparece o no se puede
///   consultar, no se envía nada.
/// - Si el guardado falla por el servidor o sin respuesta, se **vuelve a
///   consultar**: si la OS ya no aparece, quedó registrada; si sigue, no se
///   creó nada y se puede volver a enviar.
///
/// Solo decide la consulta: si devuelve la OS (p. ej. la eliminaron en el
/// sistema), se puede enviar aunque ya se haya enviado desde este equipo.
///
/// Cada foto se envía **una vez** y se esperan **todas** las respuestas antes
/// de `GuardaRecepcionNuevo`; no hay reintentos automáticos. Al volver a
/// enviar desde la misma pantalla, las fotos ya confirmadas no se repiten.
class EnvioRecepcion extends ChangeNotifier {
  EnvioRecepcion({required this.repo});

  final TallerRepository repo;

  final _confirmadas = <PhotoItem>{};
  List<PhotoItem> _fotosDelEnvio = const [];

  List<PasoEnvio> pasos = const [];
  bool enviando = false;

  /// Fracción de pasos terminados (0…1), para la barra de avance.
  double get avance {
    if (pasos.isEmpty) return 0;
    final hechos = pasos.where(
      (p) => p.estado == EstadoPaso.ok || p.estado == EstadoPaso.error,
    );
    return hechos.length / pasos.length;
  }

  /// Envía y devuelve el resultado si la recepción quedó registrada (o ya lo
  /// estaba: [ResultadoEnvio.yaRegistrada]). Lanza [ApiException] con un
  /// mensaje para el usuario si no se registró.
  Future<ResultadoEnvio> enviar({
    required ReceptionForm form,
    required Map<String, String> dto,
    required UserSession sesion,
  }) async {
    final fotos = List<PhotoItem>.of(form.fotos);
    if (!_mismas(fotos, _fotosDelEnvio)) {
      _confirmadas.clear();
      _fotosDelEnvio = fotos;
    }
    final n = fotos.length;
    final verificar = PasoEnvio('Verificando que la OS no tenga recepción');
    final guardar = PasoEnvio('Guardando recepción');
    pasos = [
      verificar,
      for (var i = 0; i < n; i++)
        _confirmadas.contains(fotos[i])
            ? PasoEnvio(
                'Foto ${i + 1} de $n',
                estado: EstadoPaso.ok,
                detalle: 'Ya enviada',
              )
            : PasoEnvio('Foto ${i + 1} de $n'),
      guardar,
    ];
    enviando = true;
    notifyListeners();

    try {
      // 0) Prevalidar: si la OS ya tiene recepción o no se puede consultar,
      // no se envía nada (ni fotos).
      verificar.estado = EstadoPaso.enCurso;
      notifyListeners();
      final pendiente = await _pendiente(form);
      if (pendiente == null) {
        verificar
          ..estado = EstadoPaso.error
          ..detalle = 'No se pudo consultar';
        throw const ApiException(
          'No se pudo verificar si la OS ya tiene recepción. No se envió '
          'nada; intenta de nuevo.',
          sinEnviar: true,
        );
      }
      if (!pendiente) {
        verificar
          ..estado = EstadoPaso.error
          ..detalle = 'Ya registrada en el sistema';
        for (final p in pasos.skip(1)) {
          if (p.estado == EstadoPaso.espera) p.detalle = 'No se envió';
        }
        _traza('[GuardaRecepcionNuevo] ${form.order.os} → YA REGISTRADA');
        return ResultadoEnvio(
          mensaje:
              'La OS ${form.order.os} ya tiene una recepción registrada. '
              'No se volvió a enviar.',
          fotosOk: 0,
          total: n,
          fallidas: const [],
          yaRegistrada: true,
        );
      }
      verificar.estado = EstadoPaso.ok;
      notifyListeners();

      // 1) Cada foto UNA vez, esperando TODAS las respuestas.
      final fallidas = <FotoFallida>[];
      for (var i = 0; i < n; i++) {
        if (_confirmadas.contains(fotos[i])) continue;
        final paso = pasos[i + 1]..estado = EstadoPaso.enCurso;
        notifyListeners();
        final reloj = Stopwatch()..start();
        try {
          await repo.enviarFoto(
            orden: form.order.idOrdenServicio,
            usuario: sesion.usuarioId,
            subsidiaria: sesion.subsidiaria.codigo,
            secuencial: i + 1,
            base64: fotos[i].base64,
            comentario: fotos[i].caption.trim(),
          );
          _confirmadas.add(fotos[i]);
          paso.estado = EstadoPaso.ok;
          _traza(
            '[ImagentoServerRecepcion] ${form.order.os} foto ${i + 1}/$n · '
            '${fotos[i].bytes.length ~/ 1024} KB · '
            '${reloj.elapsedMilliseconds} ms',
          );
        } on ApiException catch (e) {
          fallidas.add((secuencial: i + 1, motivo: e.message));
          paso
            ..estado = EstadoPaso.error
            ..detalle = e.message;
          _traza(
            '[ImagentoServerRecepcion] ${form.order.os} foto ${i + 1}/$n · '
            'ERROR ${e.message} · ${reloj.elapsedMilliseconds} ms',
          );
        }
        notifyListeners();
      }

      // 2) Con todas las respuestas: la recepción.
      guardar.estado = EstadoPaso.enCurso;
      notifyListeners();
      String mensaje;
      try {
        mensaje = await repo.guardarRecepcion(dto);
      } on ApiException catch (e) {
        _traza('[GuardaRecepcionNuevo] ${form.order.os} → ERROR ${e.message}');
        if (e.sinEnviar) {
          guardar
            ..estado = EstadoPaso.error
            ..detalle = e.message;
          throw ApiException(
            'No se envió la recepción: sin conexión. Puedes volver a '
            'enviarla.',
            statusCode: e.statusCode,
            serverMessage: e.serverMessage,
            sinEnviar: true,
          );
        }
        // Error del servidor o sin respuesta: pudo grabarse igual. La
        // consulta decide.
        guardar.detalle = 'Verificando si quedó registrada…';
        notifyListeners();
        final sigue = await _pendiente(form);
        if (sigue != false) {
          guardar
            ..estado = EstadoPaso.error
            ..detalle = e.message;
          throw ApiException(
            sigue == true
                ? 'No se registró la recepción (${e.message}). Puedes volver '
                      'a enviarla.'
                : 'La recepción puede haberse registrado (${e.message}). '
                      'Al volver a enviar se verifica antes de grabar.',
            statusCode: e.statusCode,
            serverMessage: e.serverMessage,
          );
        }
        _traza(
          '[GuardaRecepcionNuevo] ${form.order.os} → REGISTRADA (verificada)',
        );
        guardar.detalle = 'Verificada en el sistema';
        mensaje =
            'Recepción registrada (verificada en el sistema; el servidor '
            'respondió: ${e.message}).';
      }
      guardar.estado = EstadoPaso.ok;
      _traza('[GuardaRecepcionNuevo] ${form.order.os} → $mensaje');
      unawaited(
        repo.actualizarOrden(
          EventoOrden.recepcion,
          ordenId: form.order.idOrdenServicio,
          orden: form.order.os,
        ),
      );
      return ResultadoEnvio(
        mensaje: mensaje,
        fotosOk: fotos.where(_confirmadas.contains).length,
        total: n,
        fallidas: fallidas,
      );
    } finally {
      enviando = false;
      notifyListeners();
    }
  }

  /// `true` = la OS sigue apareciendo en `ConsultaRecepcion` (sin recepción);
  /// `false` = ya no aparece (recepcionada); `null` = no se pudo consultar.
  Future<bool?> _pendiente(ReceptionForm form) async {
    final o = form.order;
    try {
      final r = await repo.searchOrders(os: o.os);
      return r.any(
        (x) =>
            (o.idOrdenServicio.isNotEmpty &&
                x.idOrdenServicio == o.idOrdenServicio) ||
            x.osNumber == o.osNumber,
      );
    } on Exception catch (e) {
      _traza('[ConsultaRecepcion] ${o.os} → ERROR al verificar: $e');
      return null;
    }
  }

  /// Misma lista de fotos (mismas instancias, mismo orden).
  static bool _mismas(List<PhotoItem> a, List<PhotoItem> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (!identical(a[i], b[i])) return false;
    }
    return true;
  }

  void _traza(String linea) {
    // HABILITAR SOLO PARA VER TRAZA: quitar cuando esté en producción.
    if (kDebugMode) debugPrint(linea);
  }
}
