import '../models/chequeo_detalle.dart';
import '../models/control_calidad.dart';
import '../models/reception_models.dart';
import '../models/workshop_models.dart';

/// Contrato de acceso a datos del taller. Las pantallas dependen solo de esta
/// interfaz; la implementación se elige en [Repositories.taller].
abstract class TallerRepository {
  // --- Catálogos / datos de referencia (se cargan una vez al iniciar) ---
  Future<List<Technician>> fetchTecnicos();
  Future<List<String>> fetchTalleres();
  Future<List<String>> fetchCatalogoNovedad();
  Future<List<String>> fetchCatalogoNovedadComercial();
  Future<List<String>> fetchEstadosDispositivo();
  Future<List<String>> fetchEstadosOrden();
  Future<List<String>> fetchCalificaciones();
  Future<DeviceInfo> fetchDispositivoDemo();
  Future<List<QualityParam>> fetchParamsVehiculo();
  Future<List<QualityParam>> fetchParamsProducto();
  Future<List<ServiceItem>> fetchServicios();

  /// Directorio de O/Servicio (para resolver la orden de una O/Trabajo).
  Future<List<ServiceOrder>> fetchAllOrders();

  // --- Consultas dinámicas ---

  /// `true` si Recepción necesita un criterio para buscar (el API no tiene un
  /// listado general): la pantalla inicia vacía en lugar de mostrar todo.
  bool get recepcionRequiereCriterio;

  /// Recepción: busca por placa/serie, identificación (RUC) u OS.
  Future<List<ServiceOrder>> searchOrders({
    String placa = '',
    String identificacion = '',
    String os = '',
  });

  /// Accesorios para registrar en la recepción de [order].
  Future<List<Accessory>> fetchAccesorios(ServiceOrder order);

  /// Guarda la recepción con el JSON de [RecepcionDto] y devuelve el mensaje
  /// para el usuario. Lanza `ApiException` si falla.
  Future<String> guardarRecepcion(Map<String, String> dto);

  /// Envía UNA foto de la recepción: [orden] es el `idOrdenServicio` y
  /// [secuencial] su número (1…N). [usuario] y [subsidiaria] vienen guardados
  /// con el envío para no depender de la sesión al reanudar la cola. Lanza
  /// `ApiException` si falla.
  Future<void> enviarFoto({
    required String orden,
    required String usuario,
    required String subsidiaria,
    required int secuencial,
    required String base64,
    String comentario = '',
  });

  /// Envía UNA foto del chequeo (pestaña Imagen, origen `"CHE"`): [orden] es
  /// el `idOrdenServicio`. Lanza `ApiException` si falla.
  Future<void> enviarFotoChequeo({
    required String orden,
    required String usuario,
    required String subsidiaria,
    required String base64,
  });

  /// `GET /EnviarEmailFoto` con [query]: tras subir las fotos del chequeo,
  /// el servidor envía el correo. Devuelve el texto del servidor. Lanza
  /// `ApiException`.
  Future<String> enviarEmailFoto(Map<String, String> query);

  /// Asignación: combo Taller, con "TODOS LOS TALLERES" primero.
  Future<List<Taller>> fetchTalleresAsignacion();

  /// Asignación: técnicos que el supervisor puede asignar, sin "SIN ASIGNAR".
  Future<List<Technician>> fetchTecnicosAsignar();

  /// Asignación: O/Trabajo para asignar técnico. Con [os] el API ignora
  /// fechas y [taller] (código del combo).
  Future<List<WorkOrder>> fetchAsignacion({
    String os = '',
    String taller = '',
    bool soloRecepcionada = false,
    DateTime? desde,
    DateTime? hasta,
  });

  /// Asignación: guarda el técnico de UNA O/Trabajo y devuelve el mensaje del
  /// servidor. Lanza `ApiException` si falla.
  Future<String> guardarAsignacion(
    WorkOrder w, {
    required Technician tecnico,
    required bool fueraTaller,
    required bool fueraCiudad,
  });

  /// Chequeo: filtro Técnico, con "TODOS LOS TECNICOS" primero.
  Future<List<Technician>> fetchTecnicosChequeo();

  /// Chequeo: O/Trabajo asignadas a [tecnico] (código; "0" = todos). Lanza
  /// `ApiException` si [tecnico] está vacío.
  Future<List<WorkOrder>> fetchChequeos({
    required String tecnico,
    String os = '',
    DateTime? desde,
    DateTime? hasta,
  });

  /// Chequeo › Novedad: catálogo de Novedades con código.
  Future<List<Novedad>> fetchNovedadesChequeo();

  /// Formulario de Chequeo: orden, O/T, servicios, dispositivos, estados e
  /// incidencias de la O/Trabajo [w]. Lanza `ApiException`.
  Future<DetalleChequeo> fetchDetalleChequeo(WorkOrder w);

  /// Formulario de Chequeo: datos del dispositivo [d] de la orden de [w]
  /// (`null` si el API no tiene datos). Lanza `ApiException`.
  Future<DeviceInfo?> fetchDispositivoChequeo(WorkOrder w, ItemCombo d);

  /// `POST /Grabatrabajos` con [dto] (Finalizar chequeo). Devuelve el texto
  /// que respondió el servidor. Lanza `ApiException`.
  Future<String> guardarChequeo(Map<String, String> dto);

  /// `GET /RutaDocumentoFirma`: URL del acta de recepción (PDF) de la O/T
  /// [w]; vacía si el servidor no la devuelve. El servidor arma la URL aunque
  /// el PDF no exista. Lanza `ApiException`.
  Future<String> fetchRutaActa(WorkOrder w);

  /// `GET /RutaDocumentoFirma` tipo REVEH: URL del acta de entrega (PDF) de
  /// la orden de Salida [r], para que firme el cliente. Lanza `ApiException`.
  Future<String> fetchRutaActaEntrega(SalidaRow r);

  /// `GET /RutaDocumentoFirma` tipo RECEP: URL del acta de recepción (PDF) de
  /// [order] recién guardada (mostrador), para que firme el cliente antes de
  /// `GenerarDocumentoPdf`. Lanza `ApiException`.
  Future<String> fetchRutaActaRecepcionMostrador(ServiceOrder order);

  /// `GET /GrabaIncidencia` con [query] (Novedad › Grabar; escribe aunque
  /// sea GET). Devuelve el texto del servidor. Lanza `ApiException`.
  Future<String> grabarIncidencia(Map<String, String> query);

  /// `POST /RecepcionDocumentoTecnico` con [dto] (comentario del técnico
  /// sobre la recepción). Devuelve el texto del servidor. Lanza
  /// `ApiException`.
  Future<String> guardarRecepcionTecnico(Map<String, String> dto);

  /// O/Trabajo de ejemplo por O/Servicio y rango de fecha (modo demo; ya
  /// ninguna pantalla la usa con el API).
  Future<List<WorkOrder>> fetchWorkOrders({
    String os = '',
    DateTime? desde,
    DateTime? hasta,
  });

  /// Salida de Vehículos: filas por rango de fecha.
  Future<List<SalidaRow>> fetchSalidaRows({DateTime? desde, DateTime? hasta});

  /// Salida de Vehículos: contadores por etapa del rango de fecha.
  Future<SalidaConteos> fetchSalidaConteos({DateTime? desde, DateTime? hasta});

  /// Genera la salida de la orden [r] (solo en etapa Control). Devuelve la
  /// respuesta del servidor como texto; si falla, lanza `ApiException`.
  Future<String> generarSalida(SalidaRow r);

  /// `POST /GenerarDocumentoPdf` con [dto] (`DocumentoPdf`): el acta en PDF
  /// (recepción o entrega) con la firma del cliente. Devuelve el texto del
  /// servidor. Lanza `ApiException`.
  Future<String> generarDocumentoPdf(Map<String, String> dto);

  /// Control de Calidad: O/T chequeadas, parámetros a calificar y
  /// dispositivo de la OS [os] (ConsultarDatosControlNetsuite 1, 2 y 3).
  Future<ControlConsulta> fetchControlCalidad(String os);

  /// Foto del técnico de Control de Calidad (origen CDC): [orden] es el
  /// número de la OS sin "OS" y [ordenServicio] su id. Lanza `ApiException`
  /// si el servidor no la confirma.
  Future<void> enviarFotoControl({
    required String orden,
    required String ordenServicio,
    required int secuencial,
    required String base64,
    String comentario = '',
  });

  /// Supervisor, como Android: `ConsultarDatosControl` 1, 2 y 5 y
  /// `ConsultarComando` con los datos de [c]. No lanza: cada respuesta (o
  /// error) queda en su [ControlRespuesta].
  Future<ControlSupervisorExtra> fetchControlSupervisor(ControlConsulta c);

  /// Graba la calificación del supervisor (`POST /GuardarCabecera`).
  Future<String> guardarCabecera(Map<String, String> dto);

  /// Ejecuta un comando en la unidad (`POST /EjecutarComando`). Devuelve el
  /// `result` de la respuesta; si falla, lanza `ApiException`.
  Future<String> ejecutarComando(Map<String, String> dto);

  /// Auditoría (`POST /ActualizarOrden`): registra que la tablet grabó
  /// [evento] de la orden [ordenId] ([orden] = "OS…"). Se llama sin esperar
  /// tras cada guardado que salió bien y no lanza: si falla, queda solo en la
  /// traza.
  Future<void> actualizarOrden(
    EventoOrden evento, {
    required String ordenId,
    required String orden,
  });
}

/// Etapa que se envía en `estado` de `ActualizarOrden`.
enum EventoOrden {
  recepcion('REC'),
  asignacion('ASG'),
  chequeo('CHE'),
  salida('SAL'),
  calidadTecnico('TEC'),
  ejecutarComando('EJC'),
  calidadSupervisor('CCS');

  const EventoOrden(this.estado);

  final String estado;
}
