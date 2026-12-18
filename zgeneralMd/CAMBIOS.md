# Registro de cambios — Hunter Demo

Seguimiento de los ajustes realizados sobre la versión inicial (`main`, commit `aa6d17f init`).
Ramas de trabajo: **`avance`** (Avance 1) y **`roles-dinamicos`** (Avance 2, parte de `avance`).

---

## [Avance 9] — 27/10/2026 — Chequeo (Chequeos y Novedad): consultas contra ApiTaller

Rama `006-asignacion-tecnico`, con commit. Detalle: `specs/007-chequeo-consultas/`. Solo consultas;
guardar la novedad y guardar el chequeo van en otra spec (en espera). Regla: se respeta el esqueleto
original (`aa6d17f init`), sin ventanas nuevas.

| Archivo | Cambio |
|---|---|
| `lib/repositories/chequeo_mapper.dart` | Nuevo: parámetros de `ConsultaData` (OS solo dígitos o `0`), combo Técnico (opción 2, TODOS primero), técnico por rol y catálogo de Novedades |
| `lib/repositories/*taller_repository.dart` | `fetchTecnicosChequeo` (opción 2), `fetchChequeos` (`ConsultaData`) y `fetchNovedadesChequeo` (`ConsultasGeneralesNetsuite` opcionWs 6), API y demo |
| `lib/models/workshop_models.dart` | Nuevo `Novedad` (código/descripción) |
| `lib/models/session_models.dart` | `esSupervisor` (rol S/V) |
| `lib/widgets/common.dart` | `FilterDropdown.onChanged` admite `null` = combo bloqueado |
| `lib/screens/chequeo/chequeo_screen.dart` | Chequeos: técnico solo ve las suyas, supervisor elige técnico o TODOS; Novedad: taller del login, catálogo del API, `ConsultaSupervisor` opción 7; error con *Reintentar*. Tocar una O/T sigue el flujo original (confirmación → Recepción de Taller → Chequeo); *Grabar* de Novedad conserva su aviso original con texto "no se envió nada" |
| `lib/screens/chequeo/chequeo_recepcion_screen.dart`, `lib/state/chequeo_form_state.dart` | Las pantallas originales del chequeo abren con O/T del API (cliente y vehículo de la fila, `ChequeoMapper.ordenDesdeOt`) |
| `lib/screens/asignacion/asignacion_screen.dart` | Solo el texto del aviso tras asignar: "(solo en pantalla: aún no se guarda)" |
| `test/chequeo_test.dart` | 22 pruebas nuevas (187/187) |
| `specs/006-asignacion-tecnico/spec.md` | Mapa de rutas: dónde se llama cada una y qué falta |
| `specs/007-chequeo-consultas/casos-prueba.md`, `datos-prueba.txt` | 18 OS reales de Desa (01/01–27/10/2026) y 29 casos para probar en Chrome |

---

## [Avance 8] — 27/10/2026 — Asignación de Técnico: consulta contra ApiTaller

Rama `006-asignacion-tecnico`, commit `0e5bf6d`. Detalle: `specs/006-asignacion-tecnico/`. Solo consulta; el guardado
(`GuardartecnicoAsignadoSysHunter`) queda pendiente de confirmar con el usuario.

| Archivo | Cambio |
|---|---|
| `lib/repositories/asignacion_mapper.dart` | Nuevo: parámetros de `ConsultaSupervisor` (OS → `OS`+número o `0`, fechas `dd/MM/yyyy`, opción 7/23) y mapeo de filas y combos |
| `lib/repositories/*taller_repository.dart` | `fetchTalleresAsignacion` (opción 6), `fetchTecnicosAsignar` (opción 4) y `fetchAsignacion` (API y demo) |
| `lib/models/workshop_models.dart` | Nuevo `Taller` (código/nombre); `WorkOrder` con cliente, identificación, vehículo e ids para el guardado |
| `lib/data/mock_workshop.dart` | Las O/Trabajo de ejemplo traen cliente y vehículo de su OS |
| `lib/state/asignacion_state.dart` | Carga los combos del supervisor; busca con taller; maneja errores del API |
| `lib/screens/asignacion/asignacion_screen.dart` | Combos reales, taller del login por defecto, error con *Reintentar*; ya no usa el directorio de ejemplo |
| `test/asignacion_test.dart` | 22 pruebas nuevas (165/165) |

---

## [Avance 7] — 22/10/2026 — Actualización del logo de la app

Rama `main`, commit `0590db7`. Se reemplazó el ícono por defecto de Flutter por el logo de Hunter (águila roja) en todas las plataformas. Solo cambian imágenes; no hay cambios de código ni de `pubspec.yaml` (los íconos se reemplazaron directamente, sin `flutter_launcher_icons`).

| Archivo | Cambio |
|---|---|
| `android/app/src/main/res/mipmap-*/ic_launcher.png` | Ícono del launcher en las 5 densidades (mdpi a xxxhdpi) |
| `ios/Runner/Assets.xcassets/AppIcon.appiconset/Icon-App-*.png` | 15 tamaños del ícono de iOS (20x20 a 1024x1024) |
| `macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_*.png` | 7 tamaños del ícono de macOS (16 a 1024) |
| `web/favicon.png`, `web/icons/Icon-*.png` | Favicon e íconos PWA (192/512, normales y maskable) |
| `windows/runner/resources/app_icon.ico` | Ícono del ejecutable de Windows |

**Verificación:** en Android el ícono nuevo aparece al reinstalar la app (`flutter run` o instalar el APK); si el launcher muestra el anterior, desinstalar y volver a instalar.

---

## [Avance 6] — 20/10/2026 — Accesorios, Novedad Comercial y guardado de la recepción

Rama `logs-dispositivo`. Detalle: `specs/003-recepcion-accesorios/`, `specs/004-guardar-recepcion/`.

| Archivo | Cambio |
|---|---|
| `lib/repositories/accesorios_mapper.dart` | Nuevo: `ConsultaAccesorio` (A1/A2 + A3/A4) → accesorios, solo descripción, orden por código |
| `lib/repositories/recepcion_dto.dart` | Nuevo: `GuardarRecepcionDTO` (41 campos) con el mapeo confirmado |
| `lib/repositories/api_taller.dart` | `post()` con el mismo manejo de token y 401 que `get()` |
| `lib/repositories/api_client.dart`, `json_campos.dart` | Se conservan las respuestas `text/plain` |
| `lib/repositories/*taller_repository.dart` | `fetchAccesorios` y `guardarRecepcion` (API y demo) |
| `lib/models/reception_models.dart` | `observacion`, `empresaId`, `sucursalId`, `auditoria`; `Accessory.codigo` |
| `lib/state/reception_form.dart` | Novedad Comercial desde la OS; carga de accesorios con estados |
| `lib/screens/reception/tabs/*` | Novedad Comercial como texto; Accesorios con cargando/error/vacío |
| `lib/screens/reception/reception_detail_screen.dart` | Ventana "JSON a enviar" (Copiar/Cancelar/Enviar) y envío |
| `lib/screens/reception/reception_search_screen.dart` | La búsqueda se limpia tras un guardado exitoso |
| `test/accesorios_test.dart`, `test/guardar_recepcion_test.dart`, `test/recepcion_flujo_test.dart` | 42 pruebas nuevas (99/99), 7 de widget |

**Pendiente:** envío de las fotos en base64 a su ruta (spec 005).

---

## [Avance 5] — 19/10/2026 — Sesión global, token en caché y Recepción contra ApiTaller

Rama `logs-dispositivo`. Detalle y decisiones: `specs/002-recepcion-api/` y `specs/HISTORIAL.md`.

| Archivo | Cambio |
|---|---|
| `lib/models/session_models.dart` | `UserSession` guarda todo `LoginTaller` (`codigo`, `mensaje`, `convenio`, `usuarioNet`, `celular`, `datos`) y `dato()` |
| `lib/repositories/token_servicio.dart` | Nuevo: token de servicio en caché; renueva 60 s antes del `exp` del JWT; una sola renovación a la vez |
| `lib/repositories/api_taller.dart` | Nuevo: GET autenticado a ApiTaller con reintento único ante 401 |
| `lib/repositories/api_taller_repository.dart` | Nuevo: Recepción vía `GET /ConsultaRecepcion` (usuario y subsidiaria de la sesión); el resto sigue con datos de ejemplo |
| `lib/repositories/recepcion_mapper.dart` | Nuevo: `results[i]` → `ServiceOrder` (fecha en español, tipo desde `vehiculo`) |
| `lib/repositories/json_campos.dart` | Nuevo: lectura de JSON compartida (campos sin distinguir mayúsculas, JSON como string) |
| `lib/repositories/api_auth_repository.dart` | Usa el token en caché (`ApiTaller`); `usuarioId` `"1161.0"` → `"1161"` |
| `lib/repositories/app_repositories.dart` | `Repositories.apiTaller` compartido; `taller` usa el API con `API_BASE_URL`; `cerrarSesion()`; se quita `Repositories.api` (token sin renovar) |
| `lib/models/reception_models.dart` | `ServiceOrder` con ids opcionales del API (OS, OT, cliente, vehículo, taller) |
| `lib/repositories/taller_repository.dart`, `mock_taller_repository.dart` | `recepcionRequiereCriterio` |
| `lib/screens/reception/reception_search_screen.dart` | Con API inicia vacía y muestra los errores |
| `lib/screens/main_shell.dart` | El logout usa `Repositories.cerrarSesion()` |
| `test/recepcion_test.dart`, `test/live/login_live_test.dart`, `config/prueba.example.json` | 32 pruebas nuevas (57/57) + `ConsultaRecepcion` en vivo con `orden` |
| `README_EJECUCION.md` | Comandos para ejecutar en el celular y ver logs |

---

## [Avance 4] — 15/10/2026 — Login real contra ApiTaller + circuit breaker

Detalle y decisiones: `specs/001-login-https/` y `specs/HISTORIAL.md`.

| Archivo | Cambio |
|---|---|
| `lib/repositories/api_auth_repository.dart` | Login en 2 pasos: `POST /Login` (token de servicio) → `GET /LoginTaller` (Bearer) |
| `lib/models/session_models.dart` | `RolePermissions` (S/V todas; R recepción y turno; T recepción, turno y chequeo); `UserSession` con `usuarioId` y `taller` |
| `lib/repositories/circuit_breaker.dart` | Nuevo: 3 fallos → abierto 30 s → 1 llamada de prueba |
| `lib/repositories/api_client.dart` | Usa el circuit breaker; acepta un token explícito por llamada |
| `lib/core/app_config.dart` | `API_BASE_URL`, `API_USUARIO`, `API_CLAVE`, `API_SUBSIDIARIA` (reemplaza `AUTH_URL`) |
| `config/desa.example.json`, `config/prueba.example.json` | Plantillas; los `config/*.json` reales están en `.gitignore` |
| `.vscode/launch.json` | Ejecutar en modo demo o contra Desa |
| `test/auth_test.dart`, `test/live/`, `dart_test.yaml` | 21 unitarias + pruebas en vivo (etiqueta `live`) |

```bash
flutter run --dart-define-from-file=config/desa.json
flutter test --exclude-tags live   # unitarias
flutter test test/live             # contra Desa
```

---

## [Avance 3] — 15/10/2026 — Cliente HTTPS común (README §8)

Siguiendo la sección 8 del README, el login pasa a consumir el backend mediante un cliente único,
reutilizable por el resto de repositorios.

| Archivo | Cambio |
|---|---|
| `lib/repositories/api_client.dart` | Nuevo: `ApiClient` (HTTPS obligatorio salvo debug, JSON UTF-8, timeout 15 s, token `Bearer`, `ApiException`) |
| `lib/repositories/api_auth_repository.dart` | Usa `ApiClient`; 401/403 muestran el `mensaje` del servidor |
| `lib/repositories/app_repositories.dart` | `Repositories.session` (sesión activa) y `Repositories.api` (cliente con token) |
| `lib/screens/login_screen.dart` / `main_shell.dart` | El login guarda la sesión; el logout la borra |
| `test/auth_test.dart` | +3 pruebas: login sin token, rechazo de `http://`, token y UTF-8 (12/12) |

**Pendiente:** URL real del evento y confirmación del formato de su respuesta.

---

## [Avance 2] — 14/10/2026 — Login por URL y pantallas según rol

### Resumen

El login ya no usa credenciales fijas: consulta un servicio que dice si la sesión es válida y qué
pantallas puede ver el usuario. **Dar o quitar acceso a una pantalla se hace en el backend, sin
compilar la app de nuevo.**

### Contrato del servicio

`POST {AUTH_URL}` con cuerpo JSON:

```json
{ "usuario": "jperez", "clave": "secreta" }
```

Respuesta válida (HTTP 200):

```json
{
  "valida": true,
  "mensaje": "OK",
  "token": "eyJhbGciOi...",
  "usuario": "jperez",
  "nombre": "Juan Pérez",
  "rol": "TECNICO",
  "pantallas": ["chequeo", "calidad"]
}
```

Respuesta inválida: `{"valida": false, "mensaje": "Usuario o contraseña incorrectos"}` (HTTP 200 o 401/403).
El `mensaje` se muestra tal cual en el login.

Identificadores de pantalla: `recepcion`, `asignacion`, `chequeo`, `calidad`, `salida`.
La app las muestra siempre en el orden del flujo del taller; los ids que no conoce se ignoran
(una pantalla nueva sí requiere publicar una versión, porque su código vive en la app). Con una sola
pantalla se oculta la barra inferior; sin ninguna, el login muestra "Tu usuario no tiene pantallas asignadas".

### Configuración

```bash
# Con el servicio real (la URL se fija al compilar; los permisos no)
flutter build apk --dart-define=AUTH_URL=https://servidor/api/auth/login

# Sin AUTH_URL: usuarios de ejemplo (admin, tecnico, recepcion; clave 1234)
flutter run
```

### Archivos

| Archivo | Cambio |
|---|---|
| `lib/models/session_models.dart` | Nuevo: `UserSession` (lee la respuesta) y `AuthException` |
| `lib/repositories/auth_repository.dart` | Nuevo: contrato de autenticación |
| `lib/repositories/api_auth_repository.dart` | Nuevo: cliente HTTP del login (timeout 15 s, manejo de 401/5xx/sin conexión) |
| `lib/repositories/mock_auth_repository.dart` | Nuevo: usuarios de ejemplo con el mismo formato de respuesta |
| `lib/core/app_config.dart` | Nuevo: lee `AUTH_URL` |
| `lib/screens/app_sections.dart` | Nuevo: catálogo de pantallas (id → título, ícono, widget) |
| `lib/repositories/app_repositories.dart` | `Repositories.auth` elige mock o API según `AUTH_URL` |
| `lib/screens/login_screen.dart` | Login asíncrono con indicador de carga y mensajes del servidor |
| `lib/screens/main_shell.dart` | Arma la navegación con las pantallas de la sesión |
| `android/app/src/main/AndroidManifest.xml` | Permiso `INTERNET` (en release no viene por defecto) |
| `pubspec.yaml` | Dependencia `http` |
| `test/auth_test.dart` | 9 pruebas: contrato, filtro de pantallas, mock y cliente HTTP |

### Verificación

- `flutter analyze`: sin errores. `flutter test`: 9/9.
- Emulador (API 34): `tecnico` entra y ve solo Chequeos y Calidad; campos vacíos muestran aviso.

### Pendiente

- Guardar la sesión (token) para no pedir login al reabrir la app, y revalidarla al volver a primer plano.
- Enviar el token en las llamadas del repositorio de taller cuando exista la API.
- Si el servidor es `http://` (sin TLS), Android lo bloquea: habilitar tráfico en claro solo para ese dominio.

---

## [Avance 1] — 14/10/2026

### Resumen

| # | Tipo | Cambio | Archivos |
|---|------|--------|----------|
| 1 | Corrección | Error en pantalla al abrir Asignación, Chequeos y Salida | `asignacion_screen.dart`, `chequeo_screen.dart`, `salida_screen.dart` |
| 2 | Configuración | Compatibilidad con la versión de Dart instalada | `pubspec.yaml`, `pubspec.lock` |
| 3 | Configuración | Memoria de Gradle ajustada al equipo de desarrollo | `android/gradle.properties` |

---

### 1. Corrección: error al abrir Asignación, Chequeos y Salida

**Problema**
Al ingresar a estas pantallas en modo debug se mostraba una pantalla roja con el error:

```
dependOnInheritedWidgetOfExactType<_FocusInheritedScope>() or dependOnInheritedElement()
was called before _AsignacionScreenState.initState() completed.
```

**Causa**
La búsqueda inicial de cada pantalla se ejecuta desde `initState()`, y el método `_buscar()` llamaba a
`FocusScope.of(context)` para cerrar el teclado. Flutter no permite usar `.of(context)` dentro de
`initState()`, porque el widget aún no termina de inicializarse y no puede registrar dependencias
de sus widgets padres.

**Solución**
Se reemplazó la llamada por `FocusManager.instance`, el administrador global de foco de Flutter,
que no depende del `context` y puede usarse en cualquier momento del ciclo de vida:

```dart
// Antes
FocusScope.of(context).unfocus();

// Después
FocusManager.instance.primaryFocus?.unfocus();
```

El operador `?.` evita un error cuando ningún campo tiene el foco (lo normal al abrir la pantalla).

**Archivos modificados** (1 línea en cada método `_buscar()`):

- `lib/screens/asignacion/asignacion_screen.dart`
- `lib/screens/chequeo/chequeo_screen.dart` (2 métodos)
- `lib/screens/salida/salida_screen.dart`

**Impacto:** ninguno en el comportamiento. Al pulsar "Buscar" se sigue cerrando el teclado igual que antes.

**Por qué no se había detectado:** esta validación de Flutter solo existe en modo debug; en un APK
de release no aparece la pantalla roja.

> `_clear()` en Asignación mantiene `FocusScope.of(context)`: se ejecuta solo al pulsar un botón,
> cuando la pantalla ya está construida, por lo que no presenta el problema.

---

### 2. Configuración: versión mínima de Dart

**Problema:** `flutter pub get` fallaba con
`Because hunter_demo requires SDK version ^3.12.2, version solving failed.`
Flutter 3.44.1 incluye Dart 3.12.1.

**Solución:** se relajó la restricción en `pubspec.yaml`:

```yaml
# Antes
sdk: ^3.12.2
# Después
sdk: ^3.12.0
```

Es coherente con el README, que indica que el proyecto está validado con Flutter 3.44.x.
`pubspec.lock` se actualizó automáticamente con el mismo rango.

---

### 3. Configuración: memoria de Gradle

**Problema:** Gradle reservaba hasta 8 GB de RAM. En un equipo de 16 GB, sumando el emulador y el
IDE, el sistema se queda sin memoria y las compilaciones se vuelven lentas.

**Solución** en `android/gradle.properties`:

```properties
# Antes
org.gradle.jvmargs=-Xmx8G -XX:MaxMetaspaceSize=4G ...
# Después
org.gradle.jvmargs=-Xmx4G -XX:MaxMetaspaceSize=1G ...
```

---

### Verificación

- `flutter analyze`: sin errores.
- `flutter build apk --debug`: compila correctamente.
- Emulador Android 14 (API 34): Recepción, Asignación, Chequeos, Calidad y Salida cargan sin errores.
- Celular Samsung Galaxy A56 (ARM64): la app se instala y abre correctamente.

---

### Notas del entorno (no forman parte del repositorio)

Ajustes hechos en el equipo de desarrollo, útiles para replicar el entorno:

- **Emulador `BASICO`**: Android 14 (API 34), Pixel 4, 4 núcleos, 2 GB de RAM, gráficos por software
  (`swiftshader_indirect`). Con la GPU (`host`) o con `angle_indirect` el emulador se cerraba.
  El AVD `DEMO` (Android 37) no termina de arrancar.
- **APK para celular**: el APK que genera `flutter run` en el emulador es solo x86_64. Para un celular
  físico hay que compilar para ARM64:
  ```bash
  flutter build apk --debug --target-platform android-arm64
  ```
- **Samsung**: para instalar por cable hay que activar *Depuración USB*, reconectar el cable y aceptar
  el aviso "¿Permitir depuración USB?". Si el celular no aparece, revisar que la *Protección automática*
  esté desactivada.
- **Rendimiento**: el proyecto está dentro de OneDrive, lo que hace más lentas las compilaciones.
  Se recomienda moverlo a una ruta local como `C:\dev\hunter_demo`.
