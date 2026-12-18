# Plan técnico: 001-login-https

Basado en [spec.md](spec.md) y en la sección 8 del README (integración con backend).

## Principios

1. **El contrato manda:** `contracts/auth-login.openapi.yaml` (extraído del Swagger real) es la
   fuente de verdad. Si el API cambia, primero se actualiza el contrato y después el código.
2. **Pantallas sin cambios:** todo acceso a datos pasa por `Repositories.*`.
3. **Secretos fuera del código y de git:** `config/<ambiente>.json` + `--dart-define-from-file`.
4. **Fallar rápido y claro:** HTTPS obligatorio, timeout de 15 s y circuit breaker compartido.

## Arquitectura

```
LoginScreen ──► Repositories.auth (AuthRepository)
                  ├─ MockAuthRepository            (sin API_BASE_URL)
                  └─ ApiAuthRepository
                        1) POST /Login  {usuarioAPI, passAPI} ──► Token
                        2) GET  /LoginTaller?usuario&password&subsidiaria  (Bearer Token)
                              └─► respuesta[0].Super ──► RolePermissions ──► pantallas
                        (ambas vía ApiClient ──► CircuitBreaker compartido)
LoginScreen ──► Repositories.session ──► MainShell ──► AppSections.forIds(pantallas)
Repositorios futuros ──► Repositories.api (Bearer de la sesión + mismo CircuitBreaker)
```

## Componentes

| Componente | Archivo | Requisitos |
|---|---|---|
| `AppConfig` | `lib/core/app_config.dart` | FR-002, FR-009 |
| `ApiClient` | `lib/repositories/api_client.dart` | FR-004, FR-008, NFR-002 |
| `CircuitBreaker` | `lib/repositories/circuit_breaker.dart` | FR-007 |
| `ApiAuthRepository` | `lib/repositories/api_auth_repository.dart` | FR-001, FR-006 |
| `MockAuthRepository` | `lib/repositories/mock_auth_repository.dart` | FR-009 |
| `UserSession`, `RolePermissions` | `lib/models/session_models.dart` | FR-005 |
| `AppSections` | `lib/screens/app_sections.dart` | FR-005 |
| Config por ambiente | `config/desa.example.json`, `.gitignore` | FR-002, FR-003 |

## Manejo de credenciales

| Opción | Credenciales de servicio | Uso |
|---|---|---|
| **C (actual)** | En `config/desa.json` (fuera de git), inyectadas al compilar. Quedan en el APK. | Solo Desa |
| **A (recomendada)** | El backend emite un token por usuario desde `LoginTaller`; la app no las necesita. | Producción |
| **B** | Intermediario (n8n/servicio) que las guarda y hace los 2 pasos. | Producción si A no es posible |

Pasar de C a A o B solo cambia `ApiAuthRepository`; pantallas y `ApiClient` no cambian.

## Cómo ejecutar

```bash
cp config/desa.example.json config/desa.json   # completar; NO se versiona
flutter run --dart-define-from-file=config/desa.json
# VS Code: configuración "Hunter (ApiTaller Desa)" en .vscode/launch.json
# Celular Samsung (ARM64):
flutter build apk --debug --target-platform android-arm64 --dart-define-from-file=config/desa.json
```

## Verificación

| Nivel | Comando | Qué cubre |
|---|---|---|
| Unitarias | `flutter test --exclude-tags live` | Contrato de 2 pasos, roles, errores, HTTPS, token, circuit breaker |
| En vivo | `flutter test test/live` | Paso 1 real (token) y login completo con `config/prueba.json` |
| Manual | Samsung A56 | HU-1 y HU-2 |

## Riesgos

| Riesgo | Mitigación |
|---|---|
| Credenciales de servicio extraíbles del APK | Solo en Desa; opción A/B para producción |
| `/Login` responde 500 ante credenciales inválidas (no 401) | Todo error HTTP del paso 1 = "error de servicio" |
| `LoginTaller` recibe la clave en la query (queda en logs) | Pedir al backend `POST` con body |
| 3 claves erradas seguidas podrían abrir el circuito si `LoginTaller` responde 5xx | Confirmar el código que devuelve ante clave errada |
