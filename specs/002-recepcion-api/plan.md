# Plan técnico: 002-recepcion-api

Basado en [spec.md](spec.md). Mismos principios que la spec 001: el contrato manda, las pantallas no
dependen del origen de los datos y los secretos no van en el código.

## Arquitectura

```
LoginScreen ──► ApiAuthRepository.login
                  ├─ TokenServicio.obtener()      (caché; POST /Login solo si falta o vence)
                  └─ GET /LoginTaller ──► UserSession (todos los campos + datos)
                                            └─► Repositories.session   ◄── global

ReceptionSection ──► Repositories.taller (TallerRepository)
                       ├─ MockTallerRepository              (sin API_BASE_URL)
                       └─ ApiTallerRepository
                            searchOrders ──► ApiTaller.get('ConsultaRecepcion', {usuario, subsidiaria, …})
                            resto        ──► MockTallerRepository (fuera de alcance)

ApiTaller.get(path, query)
   1) token = TokenServicio.obtener()
   2) ApiClient.get(url, token)               (HTTPS, timeout, CircuitBreaker compartido)
   3) si 401 → TokenServicio.invalidar() → reintenta UNA vez

MainShell (logout) ──► Repositories.cerrarSesion()  → session = null + TokenServicio.invalidar()
```

## Componentes

| Componente | Archivo | Requisitos |
|---|---|---|
| `UserSession` (+ `convenio`, `usuarioNet`, `celular`, `codigo`, `mensaje`, `datos`, `dato()`) | `lib/models/session_models.dart` | FR-001 |
| `TokenServicio` (caché, `exp` del JWT, margen 60 s, una sola renovación a la vez) | `lib/repositories/token_servicio.dart` | FR-003, FR-004, FR-006 |
| `ApiTaller` (URL base + token + reintento ante 401) | `lib/repositories/api_taller.dart` | FR-005 |
| `ApiAuthRepository` (usa `TokenServicio`; guarda todos los campos) | `lib/repositories/api_auth_repository.dart` | FR-001, FR-003 |
| `ApiTallerRepository` (`searchOrders` real; resto delega al mock) | `lib/repositories/api_taller_repository.dart` | FR-008, FR-009, FR-011 |
| `RecepcionMapper` (`results[i]` → `ServiceOrder`) | `lib/repositories/recepcion_mapper.dart` | HU-3 (mapeo) |
| `ServiceOrder` (+ ids opcionales del API) | `lib/models/reception_models.dart` | HU-3 |
| `TallerRepository.recepcionRequiereCriterio` | `lib/repositories/taller_repository.dart` | HU-3.4, FR-010 |
| `Repositories` (cableado + `cerrarSesion()`) | `lib/repositories/app_repositories.dart` | FR-002, FR-007, FR-010 |
| Pantalla Recepción (lista inicial vacía + errores) | `lib/screens/reception/reception_search_screen.dart` | HU-3.4, HU-3.5 |

## Decisiones

- **Token de servicio, no de usuario.** `POST /Login` usa las credenciales de servicio, así que el
  token es el mismo para cualquier usuario y se puede compartir. Se borra igual al cerrar sesión.
- **Vencimiento por `exp` del JWT** (sin dependencias nuevas: se decodifica el payload en base64url).
  Margen de 60 s para no usar un token que vence durante la petición.
- **Reintento ante 401 solo una vez**, para no entrar en un bucle si las credenciales de servicio
  dejan de ser válidas.
- **`ApiClient` no cambia.** La renovación vive en `ApiTaller`, que pasa el token explícito.
- **Lista inicial vacía con API.** `ConsultaRecepcion` necesita un criterio; el listado general queda
  como pregunta abierta 4.

## Verificación

| Nivel | Comando | Qué cubre |
|---|---|---|
| Unitarias | `flutter test --exclude-tags live` | Sesión, token (caché, vencimiento, 401, concurrencia), mapeo y consulta |
| En vivo | `flutter test test/live` | Login + `ConsultaRecepcion` con la OS de `config/prueba.json` |
| Manual | Samsung A56 | Buscar una OS real en Recepción |
