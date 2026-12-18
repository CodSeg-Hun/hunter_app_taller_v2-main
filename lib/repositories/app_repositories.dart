import '../core/app_config.dart';
import '../models/reception_models.dart';
import '../models/session_models.dart';
import '../models/workshop_models.dart';
import 'api_auth_repository.dart';
import 'api_client.dart';
import 'api_taller.dart';
import 'api_taller_repository.dart';
import 'auth_repository.dart';
import 'circuit_breaker.dart';
import 'mock_auth_repository.dart';
import 'mock_taller_repository.dart';
import 'taller_repository.dart';

/// Punto único de acceso al repositorio (y de intercambio de fuente de datos).
///
/// Con `API_BASE_URL` se usan las implementaciones de ApiTaller; sin ella, los
/// datos de ejemplo. Ninguna pantalla depende del origen de los datos.
class Repositories {
  Repositories._();

  /// ApiTaller compartido por el login y los repositorios: un solo token de
  /// servicio en caché. `null` sin `API_BASE_URL`.
  static final ApiTaller? apiTaller = AppConfig.apiBaseUrl.isEmpty
      ? null
      : ApiTaller(
          baseUrl: AppConfig.apiBaseUrl,
          usuarioApi: AppConfig.apiUsuario,
          claveApi: AppConfig.apiClave,
          api: ApiClient(breaker: breaker),
        );

  /// Datos del taller: ApiTaller con `API_BASE_URL`; sin ella, datos de
  /// ejemplo.
  static TallerRepository taller = apiTaller == null
      ? const MockTallerRepository()
      : ApiTallerRepository(api: apiTaller!, sesion: () => session);

  /// Autenticación: ApiTaller si se compiló con `API_BASE_URL`
  /// (`--dart-define-from-file=config/desa.json`); si no, usuarios de ejemplo.
  static AuthRepository auth = apiTaller == null
      ? const MockAuthRepository()
      : ApiAuthRepository(
          baseUrl: AppConfig.apiBaseUrl,
          usuarioApi: AppConfig.apiUsuario,
          claveApi: AppConfig.apiClave,
          apiTaller: apiTaller,
        );

  /// Circuit breaker único para ApiTaller: lo comparten el login y los
  /// repositorios, así una caída detectada por uno protege a todos.
  static final CircuitBreaker breaker = CircuitBreaker();

  /// Sesión activa y global: la fija el login y la borra [cerrarSesion].
  /// Desde cualquier pantalla o repositorio: `Repositories.session!.usuarioId`.
  static UserSession? session;

  /// Logout: borra la sesión y el token en caché.
  static void cerrarSesion() {
    session = null;
    apiTaller?.tokens.invalidar();
  }

  /// Carga los catálogos/datos de referencia una sola vez al iniciar la app.
  /// Debe llamarse antes de usar [AppCatalogs].
  static Future<void> bootstrap() => AppCatalogs._load(taller);
}

/// Caché en memoria de los datos de referencia (catálogos y plantillas), que
/// las pantallas y los dropdowns consultan de forma síncrona. Se llena una vez
/// en [Repositories.bootstrap].
class AppCatalogs {
  AppCatalogs._();

  static late List<Technician> tecnicos;
  static late List<String> talleres;
  static late List<String> catalogoNovedad;
  static late List<String> catalogoNovedadComercial;
  static late List<String> estadosDispositivo;
  static late List<String> estadosOrden;
  static late List<String> calificaciones;
  static late DeviceInfo dispositivoDemo;

  // Plantillas (se clonan por orden/formulario porque su estado se edita).
  static late List<QualityParam> _tplParamsVehiculo;
  static late List<QualityParam> _tplParamsProducto;
  static late List<ServiceItem> _tplServicios;

  // Directorio de O/Servicio para resolver la orden de una O/Trabajo.
  static late List<ServiceOrder> _orders;

  /// Técnicos con "SIN ASIGNAR" al inicio (para los dropdowns de asignación).
  static List<Technician> get tecnicosConVacio => [
    Technician.sinAsignar,
    ...tecnicos,
  ];

  static List<QualityParam> newParamsVehiculo() =>
      _tplParamsVehiculo.map((p) => p.copy()).toList();
  static List<QualityParam> newParamsProducto() =>
      _tplParamsProducto.map((p) => p.copy()).toList();
  static List<ServiceItem> newServicios() =>
      _tplServicios.map((s) => s.copy()).toList();

  /// Directorio completo de O/Servicio (precargado).
  static List<ServiceOrder> get allOrders => _orders;

  /// O/Servicio por código (lanza si no existe; el directorio se precarga).
  static ServiceOrder orderFor(String os) =>
      _orders.firstWhere((o) => o.os == os);

  static Future<void> _load(TallerRepository r) async {
    // En paralelo para que el arranque sea rápido (una sola espera de red).
    final res = await Future.wait<dynamic>([
      r.fetchTecnicos(),
      r.fetchTalleres(),
      r.fetchCatalogoNovedad(),
      r.fetchCatalogoNovedadComercial(),
      r.fetchEstadosDispositivo(),
      r.fetchEstadosOrden(),
      r.fetchCalificaciones(),
      r.fetchDispositivoDemo(),
      r.fetchParamsVehiculo(),
      r.fetchParamsProducto(),
      r.fetchServicios(),
      r.fetchAllOrders(),
    ]);
    tecnicos = res[0] as List<Technician>;
    talleres = res[1] as List<String>;
    catalogoNovedad = res[2] as List<String>;
    catalogoNovedadComercial = res[3] as List<String>;
    estadosDispositivo = res[4] as List<String>;
    estadosOrden = res[5] as List<String>;
    calificaciones = res[6] as List<String>;
    dispositivoDemo = res[7] as DeviceInfo;
    _tplParamsVehiculo = res[8] as List<QualityParam>;
    _tplParamsProducto = res[9] as List<QualityParam>;
    _tplServicios = res[10] as List<ServiceItem>;
    _orders = res[11] as List<ServiceOrder>;
  }
}
