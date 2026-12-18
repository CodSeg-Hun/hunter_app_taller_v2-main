# Tareas: 001-login-https

Leyenda: `[x]` hecho y verificado · `[ ]` pendiente · `[B]` bloqueado por pregunta abierta.

## Fase 1 — Base

- [x] T001 Modelo `UserSession` + `AuthException`
- [x] T002 `AuthRepository` y `MockAuthRepository` (roles S/T/R)
- [x] T003 Catálogo `AppSections` y `MainShell` dinámico
- [x] T004 `LoginScreen` asíncrono: validación de vacíos, indicador y mensajes
- [x] T005 Permiso `INTERNET` en el manifiesto de release
- [x] T006 `ApiClient`: HTTPS, JSON UTF-8, timeout 15 s, `Bearer`, `ApiException`
- [x] T007 `Repositories.session` / `Repositories.api`; el logout borra la sesión

## Fase 2 — Contrato real (ApiTaller)

- [x] T008 Contrato real extraído del Swagger (`/Login`, `/LoginTaller`), validado con Redocly
- [x] T009 `ApiAuthRepository` en 2 pasos + mapeo de roles `RolePermissions`
- [x] T010 Config por ambiente: `config/desa.example.json`, `.gitignore`, `.vscode/launch.json`
- [x] T011 Circuit breaker compartido (`CircuitBreaker`)
- [x] T012 Pruebas unitarias (21/21) y prueba en vivo `test/live`
- [x] T013 APK ARM64 con Desa instalado en el Samsung: conecta y muestra el error de servicio
- [x] T014 Credenciales de servicio válidas; el paso 1 en vivo entrega el token
- [x] T015 Rol en `super` confirmado; `subsidiaria` opcional

## Fase 3 — Validación end-to-end

- [ ] T016 `flutter test test/live` con `config/prueba.json` (login completo)
- [x] T017a Login real en el Samsung con HALAY (rol T) → Recepción y Chequeos
- [x] T017b Probar usuarios con roles S, R y V (validado por el usuario, 15/10/2026)
- [B] T018 **Alcance A3:** definir con negocio las pantallas de cada rol, incluida "Turno", y actualizar `RolePermissions` y sus pruebas

## Fase 3b — Subsidiaria (alcance A5)

- [x] T022 Catálogo `Subsidiaria` (id, nombre, bandera) y selector en el login
- [x] T023 Enviar `subsidiaria` en `LoginTaller`; guardarla en la sesión; quitar `API_SUBSIDIARIA` de la config
- [x] T024a Pruebas: envío del id y subsidiaria no habilitada (24/24)
- [x] T024b Validado en el Samsung: selector con 4 banderas; Ecuador + HALAY → Recepción y Chequeos
- [x] T025 Ids confirmados: Ecuador 2, Colombia 4, Perú 3, Chile 5

## Fase 4 — Cierre

- [B] T019 Decidir la opción A o B para producción — pregunta 5
- [ ] T020 FR-010 (persistencia de sesión) o moverlo a una spec propia
- [ ] T021 Commit en `roles-dinamicos` y revisión antes de integrar a `main`
