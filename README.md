# App Taller — Hunter Taller

Aplicación móvil (Flutter) para la **gestión de procesos del taller de instalación/mantenimiento de dispositivos de rastreo vehicular** de Hunter. Cubre la recepción del vehículo, la asignación de técnicos, el chequeo de las órdenes de trabajo, el control de calidad y la salida del vehículo.

La app consume **ApiTaller** (que a su vez integra NetSuite) para Recepción, Asignación, Chequeo, Control de Calidad y Salida. Se compila en dos modos: **conectado** (con `--dart-define-from-file=config/<ambiente>.json`) o **demo** (sin backend, con datos de ejemplo en memoria). Ninguna pantalla depende del modo: el cambio se resuelve en la capa de repositorio. El contexto de negocio es un taller en Ecuador (identificación por RUC/cédula, O/Servicio y O/Trabajo de NetSuite).

- Versión actual: `0.1.1+12` (`pubspec.yaml`). Nombre visible del APK: **Hunter Taller**.
- Guía práctica de ejecución y logs: [`zgeneralMd/README_EJECUCION.md`](zgeneralMd/README_EJECUCION.md).
- Generar y distribuir la APK (Desa o producción): [`zgeneralMd/GENERAR_APK.md`](zgeneralMd/GENERAR_APK.md).
- Estado de cada funcionalidad y decisiones: [`specs/HISTORIAL.md`](specs/HISTORIAL.md). Cambios por versión: [`zgeneralMd/CAMBIOS.md`](zgeneralMd/CAMBIOS.md).

---

## Tabla de contenido

1. [Visión general funcional](#1-visión-general-funcional)
2. [Stack tecnológico y requisitos](#2-stack-tecnológico-y-requisitos)
3. [Estructura del proyecto](#3-estructura-del-proyecto)
4. [Arquitectura y flujo de datos](#4-arquitectura-y-flujo-de-datos)
5. [Módulos funcionales](#5-módulos-funcionales)
6. [Integración con ApiTaller](#6-integración-con-apitaller)
7. [Ejecución y pruebas](#7-ejecución-y-pruebas)
8. [Especificaciones (SDD)](#8-especificaciones-sdd)
9. [Convenciones y reglas transversales](#9-convenciones-y-reglas-transversales)
10. [Pendientes y limitaciones](#10-pendientes-y-limitaciones)

---

## 1. Visión general funcional

La app organiza el trabajo del taller en secciones accesibles desde una barra de navegación inferior. **Las pantallas visibles dependen del rol** que devuelve el login.

| #   | Sección                    | Estado                   | Propósito                                                                                                          |
| --- | -------------------------- | ------------------------ | ------------------------------------------------------------------------------------------------------------------ |
| 1   | **Recepción de Vehículos** | ApiTaller                | Buscar la O/Servicio y registrar la recepción (datos de entrega, novedad comercial, accesorios y fotos).           |
| 2   | **Asignación de Técnico**  | ApiTaller                | Asignar un técnico a las O/Trabajo de una O/Servicio (solo supervisores).                                          |
| 3   | **Chequeo de Órdenes**     | ApiTaller                | Recepción del técnico con el acta en PDF, formulario de chequeo de la O/Trabajo y registro de novedades.           |
| 4   | **Control de Calidad**     | ApiTaller                | Procesos de Técnico, Supervisor y Entrega.                                                                         |
| 5   | **Salida de Vehículos**    | ApiTaller                | Consultar el estado de las órdenes y generar la salida con el acta firmada.                                        |

La entrada **"Original"** (Chequeo con datos de ejemplo, `lib/screens/chequeo_original/`) está oculta desde el 02/12/2026: se comentó en `lib/screens/main_shell.dart`; para volver a mostrarla se descomenta esa línea.

**Conceptos de dominio:**

- **O/Servicio (Orden de Servicio):** solicitud asociada a un cliente y un vehículo (p. ej. `OS1025141913`). Es la unidad de negocio principal. Varios servicios del API esperan el número **sin** el prefijo `OS`.
- **O/Trabajo (Orden de Trabajo):** tarea concreta dentro de una O/Servicio (instalación, mantenimiento, cambio de dispositivo…). **Una O/Servicio puede tener varias O/Trabajo**, y el técnico se asigna **por O/Trabajo**.
- **Técnico / Supervisor:** el rol llega en el login. El supervisor (`Super = "S"`) asigna técnicos y puede consultar los chequeos de otros técnicos; el técnico solo ve sus O/Trabajo.
- **UsuarioNet:** código del usuario en NetSuite; es el que se envía como técnico/supervisor en los guardados.

---

## 2. Stack tecnológico y requisitos

- **Framework:** Flutter (Dart 3, `sdk: ^3.12.0`).
- **UI:** Material 3, fuente **Inter** (incluida en `assets/fonts/`), color primario `#1E3A8A`.
- **Gestión de estado:** `ChangeNotifier` + `ListenableBuilder` (sin paquetes externos de estado) y estado local de `StatefulWidget`.
- **Dependencias** (`pubspec.yaml`):
  - `http` — cliente de ApiTaller.
  - `image_picker` — fotos desde cámara o galería.
  - `geolocator` — ubicación GPS que se envía al grabar el chequeo.
  - `pdfx` — visor del acta en PDF (recepción del técnico).
  - `package_info_plus` — versión de la app en el login.
  - `intl` — formato y parseo de fechas (`dd/MM/yyyy`).
  - `flutter_lints` (dev) — reglas de análisis estático.
- **Plataformas:** Android (principal) y Chrome para desarrollo. Identificador Android: `com.example.hunter_demo` (cambiarlo obliga a reinstalar en los equipos).
- **Permisos nativos:** Android declara `INTERNET` y ubicación (`ACCESS_FINE_LOCATION`, `ACCESS_COARSE_LOCATION`); iOS declara cámara, galería y micrófono en `Info.plist`.

Requisitos para compilar: Flutter SDK (`flutter doctor` en verde para la plataforma objetivo) y Android SDK.

---

## 3. Estructura del proyecto

```
lib/
├── main.dart                     # Punto de entrada; ejecuta el bootstrap del repositorio
├── core/
│   ├── app_config.dart           # API_BASE_URL / API_USUARIO / API_CLAVE (inyectados al compilar)
│   ├── app_dates.dart            # Utilidades de fecha (hoy, formato, valores por defecto de filtros)
│   └── ubicacion.dart            # Lectura del GPS (geolocator)
├── models/                       # Entidades del dominio
│   ├── reception_models.dart     # Client, Vehicle, ServiceOrder, Accessory
│   ├── workshop_models.dart      # Technician, WorkOrder, Taller, Novedad, DeviceInfo, QualityParam…
│   ├── chequeo_detalle.dart      # Detalle de la O/Trabajo para el formulario de chequeo
│   ├── session_models.dart       # UserSession (rol, taller, UsuarioNet, pantallas)
│   ├── subsidiaria.dart
│   └── photo_item.dart           # PhotoItem (bytes + caption + base64)
├── repositories/                 # Acceso a datos
│   ├── app_repositories.dart     # Locator (API o demo), sesión global, circuit breaker y catálogos
│   ├── taller_repository.dart    # Interfaz (contrato), toda asíncrona
│   ├── api_taller_repository.dart  # Implementación contra ApiTaller
│   ├── mock_taller_repository.dart # Implementación con datos de ejemplo
│   ├── auth_repository.dart / api_auth_repository.dart / mock_auth_repository.dart
│   ├── api_taller.dart           # Llamadas a ApiTaller con token de servicio
│   ├── token_servicio.dart       # Token en caché y renovación
│   ├── api_client.dart           # HTTP: HTTPS, JSON UTF-8, timeouts, errores
│   ├── circuit_breaker.dart      # Corta las llamadas si el API está caído
│   ├── traza_api.dart            # Traza enviado/devuelto (sin token ni claves)
│   └── *_mapper.dart, recepcion_dto.dart, json_campos.dart  # JSON del API ↔ modelos
├── data/                         # Datos de ejemplo (solo modo demo y secciones ocultas)
├── state/                        # Estado de pantallas complejas (ChangeNotifier)
│   ├── reception_form.dart, envio_recepcion.dart
│   ├── asignacion_state.dart
│   ├── chequeo_form_state.dart
│   └── control_calidad_state.dart
├── screens/
│   ├── login_screen.dart
│   ├── main_shell.dart           # AppBar + NavigationBar con las pantallas del rol
│   ├── app_sections.dart         # Catálogo de secciones
│   ├── reception/                # Búsqueda, detalle, pestañas (vehículo, accesorios, fotos) y acta para firmar
│   ├── asignacion/
│   ├── chequeo/                  # Lista, recepción del técnico y formulario de 7 pestañas
│   ├── chequeo_original/         # Chequeo original con datos de ejemplo (entrada "Original", oculta)
│   ├── control_calidad/          # Técnico, Supervisor y Entrega
│   └── salida/                   # Lista por etapa, Generar Salida y acta de entrega
├── widgets/                      # Componentes reutilizables
│   ├── common.dart, filter_panel.dart, responsive.dart
│   ├── photo_collection.dart     # Galería de fotos + visor full-screen
│   ├── acta_pdf.dart             # Visor del acta (pdfx)
│   ├── firma_pad.dart            # Recuadro de firma del cliente (PNG base64)
│   ├── json_preview_dialog.dart  # Vista previa del JSON antes de enviar
│   └── respuesta_dialog.dart     # Respuesta del servidor
└── theme/app_theme.dart

config/                 # Conexión por ambiente (*.json fuera de git; solo *.example.json versionados)
specs/                  # Especificaciones SDD (001–014, 999) + HISTORIAL.md
test/                   # Pruebas unitarias y de widgets; test/live/ contra ApiTaller Desa
zgeneralMd/             # README_EJECUCION.md, GENERAR_APK.md y CAMBIOS.md
```

---

## 4. Arquitectura y flujo de datos

```
┌──────────────────────────────────────────────────────────┐
│  UI (screens/) + estado (state/)                          │
│  - Consultas y guardados → await Repositories.taller.X()  │
│  - Login                 → Repositories.auth              │
│  - Sesión                → Repositories.session           │
│  - Catálogos demo        → AppCatalogs.X (síncrono)       │
└───────────────┬───────────────────────────────────────────┘
                │
     ¿Se compiló con API_BASE_URL?
         │ sí                         │ no
         ▼                            ▼
  ApiTallerRepository          MockTallerRepository
  ApiAuthRepository            MockAuthRepository
         │                            │
         ▼                            ▼
  ApiTaller (token en caché)    data/ (datos de ejemplo)
  → ApiClient + CircuitBreaker
  → https://…/ApiTaller<ambiente>
```

### 4.1 Repositorios

- **`TallerRepository`**: interfaz con todos los métodos asíncronos (consultas, guardados y catálogos).
- **`ApiTallerRepository`**: Recepción, Asignación y Chequeo contra ApiTaller. Lo que aún no tiene servicio (catálogos de Calidad/Salida, órdenes de ejemplo) lo delega a `MockTallerRepository`.
- **`Repositories`** (`app_repositories.dart`): elige la implementación según `AppConfig.apiBaseUrl`, guarda la sesión global (`Repositories.session`) y comparte un único `CircuitBreaker` y un único `ApiTaller` entre el login y los repositorios. `cerrarSesion()` borra la sesión y el token.
- **`AppCatalogs`**: caché de catálogos de referencia cargada en `Repositories.bootstrap()` al arrancar. Hoy solo la usan el modo demo y las secciones ocultas.

### 4.2 Red

- `ApiTaller` obtiene el token con `POST /Login` (credenciales de servicio) y lo reutiliza. Si caduca, lo renueva solo.
- `ApiClient`: HTTPS obligatorio (`http://` solo en debug), JSON UTF-8, timeouts (15 s por defecto; más en guardados como `Grabatrabajos`) y errores tipificados (`ApiException.sinEnviar` distingue lo que nunca salió del teléfono).
- `TrazaApi` registra cada llamada (enviado/devuelto) sin token ni claves y con el base64 resumido. Se ve en la consola (`[API] → …`) o en `adb logcat -s flutter`.

### 4.3 Estado de pantalla

`ReceptionForm`, `EnvioRecepcion`, `AsignacionState`, `ChequeoFormState` y `ControlCalidadState` extienden `ChangeNotifier`. Muestran indicador de carga, error con *Reintentar*, no notifican tras `dispose` y descartan respuestas tardías de búsquedas anteriores.

---

## 5. Módulos funcionales

### 5.1 Login (spec 001)

- Conectado: `POST /Login` (token) + `GET /LoginTaller` (usuario, rol, taller, `UsuarioNet`, convenio, subsidiaria). El rol define las pantallas visibles.
- Demo: usuarios `admin`, `tecnico` y `recepcion`, todos con clave `1234`.
- El login muestra la versión y la fecha de compilación (`--dart-define=COMPILADO=…`). El logout del `AppBar` pide confirmación.

### 5.2 Recepción de Vehículos (specs 002–005)

- **Búsqueda** por Identificación/RUC u O/Servicio con `ConsultaRecepcion`. El campo Placa/Serie está deshabilitado.
- **Detalle** con tres pestañas:
  - **Datos del Vehículo:** datos de entrega, observaciones y **Novedad Comercial** (precargada con `consideracion` de la OS).
  - **Accesorios:** checklist desde `ConsultaAccesorio` y campo de novedades.
  - **Fotos:** mínimo **3** y máximo **10**, con comentario por foto.
- **Envío en línea** con ventana de avance: una llamada por foto a `ImagentoServerRecepcion` y, al terminar todas, `GuardaRecepcionNuevo`. Antes de enviar se muestra la vista previa del JSON.
- **Acta y firma del cliente (como Salida):** ya registrada la recepción se abre **Acta de Recepción · OS…** con el PDF (`RutaDocumentoFirma` tipo `RECEP`) y el recuadro de firma (opcional). *Generar recepción* envía `GenerarDocumentoPdf` tipo `RECEP` con la firma (vacía si no firmó), con *Reintentar* si falla. La firma no se guarda en el servidor por otra vía. Mientras se genera se muestra "Generando recepción…" y *Finalizar recepción* y *Atrás* quedan bloqueados.
- No hay reintentos automáticos de un guardado ambiguo (timeout, 5xx). Queda **"Por confirmar"** con *Reintentar* y *Ya está registrada*, para no duplicar la recepción.

### 5.3 Asignación de Técnico (spec 006)

- Solo para supervisores. Filtros: fecha (un día), taller, técnico y O/Servicio. Combos desde `ConsultatecnicoAsignar`.
- Lista desde `ConsultaSupervisor`, agrupada por O/Servicio. Con O/Servicio, el servidor ignora fecha y taller.
- Guardado con `GuardartecnicoAsignadoSysHunter`, con vista previa del JSON. *Cancelar* conserva lo marcado.

### 5.4 Chequeo de Órdenes (specs 007–010)

Dos sub-pestañas (conservan su estado al cambiar):

- **Chequeos:** lista desde `ConsultaData`, una tarjeta por O/Servicio con sus O/Trabajo. El técnico solo ve las suyas; el supervisor ve las suyas por defecto y puede elegir otro técnico o TODOS.
  1. **Recepción del técnico:** muestra el **acta en PDF** (`RutaDocumentoFirma`), *Con/Sin novedad* y una **Observación** que se graba con `RecepcionDocumentoTecnico`. Solo después de grabarla se ofrece *Continuar al chequeo*.
  2. **Formulario de chequeo** con 7 pestañas: Vehículo, Cliente, Dispositivo, Ordenes, Servicios, Imagen y Motivo. El detalle viene de `ConsultasGenerales`/`ConsultaOrdenes`. El historial de incidencias viene de `ConsultarIncidencias`.
     - **Dispositivo:** lógica por tipo (001 LoJack / 002 rastreo); el estado depende de la acción de la O/Trabajo. Al confirmar *Datos Correctos* (con la Ubicación), la O/Trabajo pasa a **TRABAJANDO** en la pestaña Ordenes, salvo que el técnico ya haya elegido otro estado.
     - **Imagen:** una llamada por foto a `ImagentoServer` (origen `CHE`, POST) y luego `EnviarEmailFoto`.
     - **Motivo:** catálogo real y comentario, grabados con `GrabaIncidencia`.
     - **Finalizar chequeo:** antes de grabar vuelve a consultar `ConsultaData` (mismos filtros de la lista) para tomar el **técnico actual** de cada O/Trabajo; si alguna sigue sin técnico avisa "Sin técnico asignado" y no graba. Luego `Grabatrabajos` (uno por O/Trabajo) con la ubicación GPS, el técnico asignado y el supervisor si graba uno.
- **Novedad:** consulta del día con `ConsultaSupervisor` (opción 7) y catálogo `ConsultasGeneralesNetsuite` (opción 6). Graba con `GrabaIncidencia`.

### 5.5 Control de Calidad (spec 011)

Misma estructura que la pantalla original; busca por número de OS y muestra la O/Servicio en la lista.

- **Técnico:** datos del producto y *Guardar chequeo*, que sube las fotos de soporte (`ImagentoServerRecepcion`, origen `CDC`, `orden` = número de la OS sin "OS" y `ordenservicio` = id).
- **Supervisor:** *Datos del Vehículo* y *Calificar Productos* con el combo BUENO/MALO (todo empieza en "Seleccione"). Si falta algún dato, "No puede continuar en el proceso faltan datos" (lógica de Android). *Aprobar* graba con `GuardarCabecera` (`orden` = número de la OS sin "OS") y limpia la pantalla. *Rechazar* aún no tiene ruta.
- **Entrega:** datos del dispositivo y *Detalle del Servicio* con los comandos del vehículo; tocar uno lo ejecuta en la unidad real (`EjecutarComando`), con confirmación.

### 5.6 Salida de Vehículos (spec 011)

Lista por rango de fechas (Fecha Inicio libre, Fecha Final fija en hoy) con contadores por etapa. Solo las órdenes en **Control** muestran *Generar Salida*: `GenerarEntregaVehiculo` con `envio` = N (crea el acta sin enviarla), luego el acta de entrega para que el cliente la revise y firme (opcional) y `GenerarDocumentoPdf` tipo `REVEH` con la firma (con *Reintentar* si falla).

---

## 6. Integración con ApiTaller

Base: `API_BASE_URL` (Desa: `https://hunterapi.hunter.com.ec:9444/ApiTallerDesa`). Todas las llamadas llevan `Authorization: Bearer <token>` y, salvo el login, `subsidiaria`. La URL completa de cada ruta es `API_BASE_URL/<Ruta>`.

**Dónde está cada llamada:** todas las rutas del taller se llaman desde `lib/repositories/api_taller_repository.dart` (la columna *Código* indica la línea); el login, desde `lib/repositories/api_taller.dart` (`Login`) y `lib/repositories/api_auth_repository.dart` (`LoginTaller`). La forma exacta de parámetros y respuestas está en el contrato de cada spec: `specs/NNN/contracts/*.openapi.yaml`. Con `MODO_DEBUG` cada llamada queda en el logcat con la línea `[API]` (`adb logcat -s flutter:I`).

#### Login (spec 001)

| Ruta | Método | Para qué | Código |
| ---- | ------ | -------- | ------ |
| `Login` | POST | Token de servicio | `api_taller.dart:22` |
| `LoginTaller` | GET | Usuario, rol y pantallas | `api_auth_repository.dart:51` |

#### Recepción de Vehículos (specs 002–005)

| Ruta | Método | Para qué | Código |
| ---- | ------ | -------- | ------ |
| `ConsultaRecepcion` | GET | Buscar la OS (identificación u OS) | `:57` |
| `ConsultaAccesorio` | GET | Accesorios de la orden (`opcion=20`) | `:71` |
| `ImagentoServerRecepcion` | POST | Una foto por llamada | `:113` |
| `GuardaRecepcionNuevo` | POST | Guardar la recepción | `:86` |
| `RutaDocumentoFirma` | GET | Acta de recepción en PDF (tipo `RECEP`, `orden` **con** "OS"), ya registrada la recepción, para la firma | `:396` |
| `GenerarDocumentoPdf` | POST | Acta de recepción (tipo `RECEP`) con la `firma` del cliente (vacía si no firmó), al pulsar *Generar recepción* | `:623` |

#### Asignación de Técnico (spec 006)

| Ruta | Método | Para qué | Código |
| ---- | ------ | -------- | ------ |
| `ConsultatecnicoAsignar` | GET | Combos de taller (`opcion=6`) y técnicos (`opcion=4`) | `:177` |
| `ConsultaSupervisor` | GET | Lista de O/Trabajo | `:194` |
| `GuardartecnicoAsignadoSysHunter` | POST | Guardar la asignación (una por O/Trabajo) | `:222` |

#### Chequeo de Órdenes (specs 007–010)

| Ruta | Método | Para qué | Código |
| ---- | ------ | -------- | ------ |
| `ConsultatecnicoAsignar` | GET | Combo Técnico del filtro (`opcion=2`) | `:177` |
| `ConsultaData` | GET | Chequeos del técnico; se repite al *Finalizar* para tomar el técnico actual | `:263` |
| `ConsultaSupervisor` | GET | Novedad (`opcion=7`) | `:194` |
| `ConsultasGeneralesNetsuite` | GET | Catálogo de novedades (`opcionWs=6`) y estados del dispositivo | `:280`, `:311` |
| `ConsultasGenerales` | GET | Estados de la orden | `:315` |
| `ConsultaOrdenes` | GET | Formulario: orden, trabajos, servicios y dispositivos (opciones 1–5) | `:474` |
| `ConsultarIncidencias` | GET | Historial de incidencias | `:490` |
| `RutaDocumentoFirma` | GET | Acta de recepción en PDF (tipo `RECEP`, `orden` **con** "OS": el PDF se llama `…_OS_OS…`) | `:381` |
| `RecepcionDocumentoTecnico` | POST | Observación de la recepción del técnico | `:444` |
| `ImagentoServer` | POST | Fotos del chequeo (origen `CHE`) | `:135` |
| `EnviarEmailFoto` | GET (escribe) | Correo con las fotos | `:430` |
| `GrabaIncidencia` | GET (escribe) | Motivo y novedad | `:426` |
| `Grabatrabajos` | POST | Finalizar chequeo (solo si todas las O/T tienen técnico) | `:366` |

#### Control de Calidad (spec 011)

| Ruta | Método | Para qué | Código |
| ---- | ------ | -------- | ------ |
| `ConsultarDatosControlNetsuite` | GET | Buscar la OS (`ordenservicio` = número sin "OS"): opción 3 (cliente, vehículo, dispositivo) y luego 1 (O/T) y 2 (parámetros) | `:637` |
| `ImagentoServerRecepcion` | POST | Técnico: fotos de soporte (origen `CDC`; `orden` = número sin "OS", `ordenservicio` = id) | `:758` |
| `ConsultarDatosControl` | GET | Supervisor: datos del vehículo (1), combo (2) y fotos del técnico (5); `ordenServicio` = id | `:696` |
| `ConsultarComando` | GET | Entrega: comandos del dispositivo (`opcion=2`; `orden` = id) | `:703` |
| `GuardarCabecera` | POST | Supervisor: *Aprobar* (`orden` = número sin "OS") | `:777` |
| `EjecutarComando` | POST | Entrega: ejecutar un comando en la unidad (`orden` = id) | `:787` |

#### Salida de Vehículos (spec 011)

| Ruta | Método | Para qué | Código |
| ---- | ------ | -------- | ------ |
| `ConsultaRecepcionGeneral` | GET | Lista (`opcion=8`) y contadores (`opcion=9`) | `:585` |
| `RutaDocumentoFirma` | GET | Acta de entrega (tipo `REVEH`, `orden` sin "OS", como `GenerarEntregaVehiculo`), después de generar la salida, para la firma del cliente | `:388` |
| `GenerarEntregaVehiculo` | GET (escribe) | *Generar Salida* con `envio` = N, `firma` vacía y `orden` sin "OS" | `:610` |
| `GenerarDocumentoPdf` | POST | Acta de entrega (tipo `REVEH`) con la `firma` del cliente (PNG base64), después de *Generar Salida* | `:623` |

#### Auditoría de la orden (spec 012)

| Ruta | Método | Para qué | Código |
| ---- | ------ | -------- | ------ |
| `ActualizarOrden` | POST | Tras cada guardado que salió bien: `estado` REC, ASG, CHE, SAL, TEC, EJC o CCS (en segundo plano, fuera del circuit breaker). `orden` va **con** "OS" en todos: sin "OS" responde HTTP 200 con "Error, verifique la orden de servicio" (probado en Desa el 02/12) | `:805` |

**Configuración:** `config/<ambiente>.json` (fuera de git) define `API_BASE_URL`, `API_USUARIO`, `API_CLAVE` y `MODO_DEBUG`; ver `config/desa.example.json`. Con `"MODO_DEBUG": true` cada guardado muestra lo que se envía (**JSON a enviar**) y lo que se recibe (**Respuesta del servidor**); con `false` (o sin la clave) es la versión del usuario final: se envía directo y los errores se muestran con un mensaje simple. Van en texto plano y quedan dentro del APK. Solo es aceptable para Desa; para producción el servidor debería guardar las credenciales de servicio (opciones en la spec 001).

---

## 7. Ejecución y pruebas

El detalle (celular, Chrome, VS Code, logs, producción) está en [`zgeneralMd/README_EJECUCION.md`](zgeneralMd/README_EJECUCION.md). Resumen:

```bash
flutter pub get

# Conectado a Desa (requiere config/desa.json)
flutter run -d <id-del-celular> --dart-define-from-file=config/desa.json
flutter run -d chrome --dart-define-from-file=config/desa.json

# Modo demo (sin backend; usuarios admin/tecnico/recepcion, clave 1234)
flutter run
```

> Sin `--dart-define-from-file` la app entra en modo demo y tu usuario real responde "Usuario o contraseña incorrectos".

VS Code (`.vscode/launch.json`): **Hunter (ApiTaller Desa)**, **Hunter (Chrome release, ApiTaller Desa)** y **Hunter (demo, sin backend)**.

**APK para los usuarios** (Desa o producción): paso a paso, qué archivo entregar, cómo instalarla y problemas comunes en [`zgeneralMd/GENERAR_APK.md`](zgeneralMd/GENERAR_APK.md). Resumen:

```bash
# MODO_DEBUG en false y versión subida en pubspec.yaml (+N)
flutter build apk --release --obfuscate --split-debug-info=build/symbols/<versión> --dart-define-from-file=config/desa.json --dart-define=COMPILADO="$(date '+%d/%m/%Y %H:%M')"
# Entregar: build/app/outputs/flutter-apk/app-release.apk (copiada como HunterTaller-<versión>-<ambiente>.apk)
```

**Pruebas:**

```bash
flutter test --exclude-tags live      # unitarias y de widgets (sin red)
flutter test test/live/               # contra ApiTaller Desa (requiere config/desa.json; el login también config/prueba.json)
flutter analyze
```

Las pruebas `live` están etiquetadas `live` (`dart_test.yaml`) y algunas **escriben** en Desa (asignación, chequeo, fotos).

---

## 8. Especificaciones (SDD)

Se trabaja con *Spec-Driven Development*: cada spec tiene `spec.md` (qué y por qué), `tasks.md` (avance) y `contracts/*.openapi.yaml` (rutas, parámetros y respuestas del backend). El control diario de cambios, decisiones y pendientes está en [`BITACORA.md`](BITACORA.md); la tabla de specs y lo anterior al 25/11/2026, en [`specs/HISTORIAL.md`](specs/HISTORIAL.md).

| Spec | Funcionalidad                                                    |
| ---- | ---------------------------------------------------------------- |
| 001  | Login HTTPS contra ApiTaller con pantallas por rol               |
| 002  | Sesión global, token en caché y búsqueda de Recepción            |
| 003  | Novedad Comercial y Accesorios de la recepción                   |
| 004  | Guardar la recepción con vista previa del JSON                   |
| 005  | Fotos de la recepción y envío en línea                           |
| 006  | Asignación de Técnico (consulta y guardado)                      |
| 007  | Chequeo: consultas (Chequeos y Novedad)                          |
| 008  | Formulario de chequeo: fotos, Motivo, Dispositivo y guardado     |
| 009  | Recepción del técnico con el acta en PDF                         |
| 010  | Observación en la recepción del técnico                          |
| 011  | Control de Calidad y Salida de Vehículos                         |
| 012  | Auditoría de la orden (`ActualizarOrden`) tras cada guardado     |
| 013  | Datos del dispositivo en el Chequeo como Android                 |
| 014  | Actas con la firma del cliente (Salida y Recepción)              |
| 999  | Pruebas de estrés y unitarias (backlog)                          |

---

## 9. Convenciones y reglas transversales

- **Esqueleto original:** no se crean ventanas ni diálogos nuevos sin acordarlo; lo no implementado conserva su ventana original y solo cambia el texto del mensaje.
- **Filtros de fecha de un solo día:** _Fecha Inicio_ carga **hoy**, _Fecha Final_ está deshabilitada e igualada, sin fechas futuras (`core/app_dates.dart`). Excepción: en Salida la Fecha Final queda fija en hoy y se consulta de la Fecha Inicio a hoy.
- **Sin datos de ejemplo** en pantallas conectadas al API; **mensajes simples** al usuario (sin códigos HTTP, JSON ni nombres de rutas).
- **Comentarios del código:** puntuales, sin referencias a specs ni historial (eso va en `BITACORA.md`).
- **Tipos y longitudes:** Identificación/RUC numérico 13, O/Servicio numérico 12, Chasis 17. Texto con longitud por defecto 50 y contador.
- **Envíos:** botón bloqueado y sin *Atrás* mientras se envía; vista previa del JSON antes de guardar; sin reintentos automáticos de operaciones que pudieron grabarse.
- **Fotos:** cámara o galería (`image_picker`), comentario por foto, una llamada por foto y conversión a `base64` una sola vez.
- **Formato de código:** `dart format` solo sobre los archivos tocados, nunca sobre `lib/` o `test/` completos.
- **Diseño responsive:** panel de filtros colapsable y `AutoGrid` según el ancho (`widgets/responsive.dart`). Tema en `theme/app_theme.dart`.

---
