import 'dart:convert';

import 'package:intl/intl.dart';

import '../core/app_config.dart';
import '../core/ubicacion.dart';
import '../models/session_models.dart';
import '../state/reception_form.dart';

/// Arma el cuerpo de `POST /GuardaRecepcionNuevo` (`GuardarRecepcionDTO`)
/// desde la sesión, la orden y el formulario. El mapeo se corrige solo aquí.
class RecepcionDto {
  RecepcionDto._();

  /// Campos del DTO en el orden del Swagger; `tecnico` va al final. La firma
  /// del cliente no va aquí: va en GenerarDocumentoPdf.
  static const campos = [
    'usuario', 'cliente', 'orden', 'vehiculo', 'email', 'control', //
    'accesorios', 'odometro', 'combustible', 'llave', 'hora', 'recepcion',
    'novedad', 'empresa', 'sucursal', 'fecha', 'novedadA', 'novedadB',
    'novedadC', 'novedadD', 'recibe', 'entrega', 'novedadE', 'novedadF',
    'novedadG', 'novedadH', 'novedadI', 'novedadJ', 'vehiculoNet', 'ordenNet',
    'clienteNet', 'subsidiaria', 'ordenServicio', 'idordenservicio',
    'customer', 'correo', 'comentario', 'entregaa', 'recibea', 'opcion',
    'taller', 'latitud', 'longitud', 'tecnico',
  ];

  /// [ubicacion] es el GPS al finalizar; `null` (GPS apagado, sin permiso o
  /// sin señal) envía latitud y longitud vacías. [ahora] es la hora del
  /// teléfono al guardar.
  static Map<String, String> desde({
    required ReceptionForm form,
    required UserSession sesion,
    Coordenadas? ubicacion,
    DateTime? ahora,
  }) {
    final o = form.order;
    final t = ahora ?? DateTime.now();
    final correo = AppConfig.modoDebug ? AppConfig.correoDebug : form.email;
    final valores = <String, String>{
      // `auditoria` de ConsultaRecepcion; si no viene, se genera igual.
      'recepcion': o.auditoria.isNotEmpty ? o.auditoria : auditoria(t),
      'usuario': sesion.usuarioId,
      // Usuario con el que se ingresó a la app, en mayúsculas (HALAY).
      'tecnico': sesion.usuario.toUpperCase(),
      'subsidiaria': sesion.subsidiaria.codigo,
      'taller': o.idTaller,
      'orden': o.idOrdenServicio,
      'ordenServicio': o.os,
      'ordenNet': o.os,
      'idordenservicio': o.idOrdenServicio,
      'cliente': o.client.ruc, // identificación (cédula/RUC)
      'clienteNet': o.idCliente,
      'customer': o.client.ruc, // identificación (no idCliente)
      'vehiculo': o.idVehiculo,
      'vehiculoNet': o.idVehiculo,
      'empresa': o.empresaId,
      'sucursal': o.sucursalId,
      'email': correo,
      'correo': correo,
      'recibe': form.recibeCliente,
      'recibea': form.recibeCliente,
      'entrega': form.entregaCliente,
      'entregaa': form.entregaCliente,
      // Observaciones sin llenar: 0, y la fecha y hora del teléfono.
      'odometro': _oDefecto(form.odometro, '0'),
      'combustible': _oDefecto(form.combustiblePct, '0'),
      'llave': _oDefecto(form.cantidadLlave, '0'),
      'control': _oDefecto(form.cantidadControles, '0'),
      // El formulario guarda dd/MM/yyyy; el API espera dd-MM-yyyy.
      'fecha': _oDefecto(
        form.fechaEntrega,
        DateFormat('dd/MM/yyyy').format(t),
      ).replaceAll('/', '-'),
      'hora': _oDefecto(form.horaEntrega, DateFormat('HH:mm').format(t)),
      'novedad': _novedad(form),
      'comentario': form.novedadComercial,
      // Comentario de la foto i en novedadA … novedadJ (máximo 10 fotos).
      for (var i = 0; i < _camposFoto.length && i < form.fotos.length; i++)
        _camposFoto[i]: form.fotos[i].caption,
      'accesorios': [
        for (final a in form.accesorios)
          if (a.selected) a.codigo.isEmpty ? a.name : a.codigo,
      ].join(','),
      'latitud': ubicacion?.latitud ?? '',
      'longitud': ubicacion?.longitud ?? '',
    };
    return {for (final c in campos) c: valores[c]?.trim() ?? ''};
  }

  static String _oDefecto(String valor, String defecto) =>
      valor.trim().isEmpty ? defecto : valor;

  static const _camposFoto = [
    'novedadA', 'novedadB', 'novedadC', 'novedadD', 'novedadE', //
    'novedadF', 'novedadG', 'novedadH', 'novedadI', 'novedadJ',
  ];

  /// Novedades de Observaciones y de Accesorios en un solo campo (solo las
  /// partes con texto).
  static String _novedad(ReceptionForm form) {
    final obs = form.novedadesObservaciones.trim();
    final acc = form.novedadesAccesorios.trim();
    return [
      if (obs.isNotEmpty) obs,
      if (acc.isNotEmpty) 'Accesorios: $acc',
    ].join(' | ');
  }

  /// `[TABLET].[dd/MM/yyyy].[HH:mm:ss:SSS]`, el formato de `auditoria`.
  static String auditoria(DateTime t) =>
      '[TABLET].[${DateFormat('dd/MM/yyyy').format(t)}]'
      '.[${DateFormat('HH:mm:ss:SSS').format(t)}]';

  /// JSON indentado para la vista previa y el log.
  static String json(Map<String, String> dto) =>
      const JsonEncoder.withIndent('  ').convert(dto);
}
