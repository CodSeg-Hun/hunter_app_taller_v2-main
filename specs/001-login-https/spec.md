# Especificación: Login contra ApiTaller con pantallas por rol

| Campo | Valor |
|---|---|
| Id | 001-login-https |
| Rama | `roles-dinamicos` (no se integra a `main` hasta aprobar) |
| Estado | En validación — login real funcionando en Samsung (rol T); faltan roles S/R/V y decisiones de producción |
| Versión | 2 (15/10/2026): contrato real de ApiTaller. v1 era un contrato propuesto. |

## Contexto

El login valida al usuario del taller contra **ApiTaller** (HTTPS) y, según su **código de rol**,
la app muestra solo las pantallas permitidas. El API exige un token que se obtiene con
**credenciales de servicio**; esas credenciales no deben quedar en el código ni en git.

## Alcance

| # | Elemento | Estado |
|---|---|---|
| A1 | Login en 2 pasos contra ApiTaller (`/Login` + `/LoginTaller`) | ✅ Hecho y validado |
| A2 | Mostrar solo las pantallas permitidas según el rol (`S`, `R`, `V`, `T`) | ✅ Mecanismo hecho |
| A3 | **Definición de las pantallas que ve cada rol** | ⏳ **Pendiente de definir** (usuario de negocio) |
| A4 | Credenciales fuera del código y de git; circuit breaker | ✅ Hecho |
| A5 | **Selector de subsidiaria** en el login (Ecuador, Colombia, Perú, Chile, con bandera), enviado a `LoginTaller` | ✅ Hecho y validado en el Samsung |

**A3 — Definición pendiente.** El mapa de la sección HU-2 es **provisional**. Falta definir con negocio:

- Qué pantallas ve cada rol (`S`, `R`, `V`, `T`), incluidos los sub-procesos de Control de Calidad
  (Técnico / Supervisor / Entrega) si aplica.
- A qué pantalla corresponde "Turno" (hoy no existe en la app y se ignora).
- Si el mapa debe ser dinámico (lo devuelve el backend) o fijo en la app (`RolePermissions`, requiere
  publicar versión para cambiarlo).

Cuando se defina, solo cambia `RolePermissions` (o el contrato si lo envía el backend) y sus pruebas.

**Fuera de alcance:** consumo del API en las pantallas del taller (siguen con datos de ejemplo;
spec posterior), recuperación de contraseña y persistencia de sesión (FR-010).

## Historias de usuario

### HU-1 — Iniciar sesión contra ApiTaller (P1)

Como usuario del taller, quiero ingresar con mi usuario y clave y que el sistema valide mi sesión,
para usar la app solo si estoy autorizado.

**Escenarios de aceptación**

1. **Dado** credenciales válidas, **cuando** pulso *Iniciar sesión*, **entonces** la app obtiene el
   token (`POST /Login`), valida al usuario (`GET /LoginTaller` con Bearer) y abre el menú principal.
2. **Dado** credenciales inválidas (`respuesta` vacía), **entonces** veo "Usuario o contraseña
   incorrectos" y sigo en el login.
3. **Dado** que `LoginTaller` devuelve `Mensaje` sin rol válido, **entonces** veo ese mensaje.
4. **Dado** usuario o clave vacíos, **entonces** veo "Ingresa usuario y contraseña" y no se llama al API.
5. **Dado** que falla el paso 1 (credenciales de servicio), **entonces** veo "La app no pudo
   autenticarse con el servicio. Contacta a soporte." (el usuario no puede corregirlo).
6. **Dado** que no hay red o el API no responde en 15 s, **entonces** veo un mensaje de conexión.
7. **Dado** 3 fallos seguidos del servidor (red, timeout o 5xx), **entonces** la app deja de llamar
   durante 30 s y avisa "El servicio no está disponible. Intenta de nuevo en N s." (circuit breaker).

### HU-2 — Ver solo las pantallas de mi rol (P1)

**Escenarios de aceptación** (código de rol en `LoginTaller.super`). ⚠️ Mapa **provisional**, ver alcance A3.

| Rol | Descripción | Pantallas |
|---|---|---|
| `S` | Supervisor | Todas |
| `V` | Supervisor / Técnico / Recepción | Todas |
| `R` | Receptor | Recepción, Turno |
| `T` | Técnico / Recepción | Recepción, Turno, Chequeo |

1. **Dado** un usuario `T`, **entonces** ve Recepción y Chequeo (Turno cuando exista).
2. **Dado** una sola pantalla, **entonces** se muestra sin barra inferior.
3. **Dado** un usuario identificado con un rol desconocido, **entonces** ve "Tu usuario no tiene
   un rol válido para la app".

### HU-4 — Elegir la subsidiaria al ingresar (P1)

Como usuario, quiero elegir el país (subsidiaria) con el que trabajo al iniciar sesión, para que el
sistema valide mi acceso en esa subsidiaria.

**Escenarios de aceptación**

1. El login muestra, debajo de la contraseña, un selector **Subsidiaria** con 🇪🇨 Ecuador,
   🇨🇴 Colombia, 🇵🇪 Perú y 🇨🇱 Chile (bandera + nombre). Por defecto: Ecuador.
2. **Dado** que elijo una subsidiaria, **cuando** inicio sesión, **entonces** su id se envía en
   `GET /LoginTaller?...&subsidiaria=<id>`.
3. **Dado** una subsidiaria sin id definido, **cuando** inicio sesión, **entonces** veo "La
   subsidiaria <país> aún no está habilitada" y no se llama al API.
4. La subsidiaria elegida queda en la sesión para las llamadas siguientes.
5. **Decisión (05/11/2026):** la lista de subsidiarias se queda **fija en el código**
   (`lib/models/subsidiaria.dart`: Ecuador 2, Perú 3, Colombia 4, Chile 5); no se consulta al API.

| País | Id `subsidiaria` |
|---|---|
| Ecuador | `2` |
| Colombia | `4` |
| Perú | `3` |
| Chile | `5` |

Ids confirmados por el usuario el 15/10/2026.

### HU-3 — Sesión para las llamadas siguientes (P2)

1. **Dado** una sesión activa, los repositorios envían `Authorization: Bearer <token>`.
2. **Dado** que el usuario cierra sesión, la sesión se borra.

## Requisitos funcionales

| Id | Requisito | Estado |
|---|---|---|
| FR-001 | El login DEBE seguir `contracts/auth-login.openapi.yaml` (2 pasos). | Hecho |
| FR-002 | URL, credenciales de servicio y subsidiaria DEBEN venir de `config/<ambiente>.json` vía `--dart-define-from-file`, nunca del código. | Hecho |
| FR-003 | `config/*.json` NO DEBE versionarse; solo `config/*.example.json`. | Hecho |
| FR-004 | La app DEBE rechazar URLs que no sean `https://` (salvo debug). | Hecho |
| FR-005 | Pantallas según el mapa de roles de HU-2; ids desconocidos se ignoran. | Hecho |
| FR-006 | Mensajes de error según HU-1 (escenarios 2, 3, 5 y 6). | Hecho |
| FR-007 | Circuit breaker compartido por todo ApiTaller: 3 fallos → abierto 30 s → 1 llamada de prueba. Los 4xx no cuentan. | Hecho |
| FR-008 | Token `Bearer` en llamadas posteriores; se borra al cerrar sesión. | Hecho |
| FR-009 | Sin `API_BASE_URL` la app DEBE funcionar con usuarios de ejemplo (`admin`=S, `tecnico`=T, `recepcion`=R). | Hecho |
| FR-011 | La subsidiaria se elige en el login (HU-4) y DEBE enviarse a `LoginTaller`; ya no se configura en `config/*.json`. | Hecho |
| FR-010 | Persistir la sesión entre aperturas. [NEEDS CLARIFICATION: ¿se requiere? ¿vencimiento del token?] | Pendiente |

## Requisitos no funcionales

- NFR-001: Las claves nunca se imprimen ni se registran (incluidas las pruebas en vivo).
- NFR-002: JSON en UTF-8; lectura de campos sin distinguir mayúsculas (`Token`/`token`).
- NFR-003: Ninguna pantalla funcional cambia.
- NFR-004 (riesgo aceptado solo en Desa): los valores de `--dart-define` quedan dentro del APK.
  Para producción las credenciales de servicio NO deben ir en la app (opciones A/B del plan, en git, commit `ca3357f`).

## Preguntas abiertas

1. [NEEDS CLARIFICATION] `POST /Login` responde **500 con cuerpo vacío** tanto con las credenciales
   de `config/desa.json` como con credenciales falsas. ¿Son correctas? ¿Funcionan en Swagger?
2. [NEEDS CLARIFICATION] ¿El código de rol llega en `Super`? (supuesto actual)
3. [NEEDS CLARIFICATION] ¿Qué pantalla es "Turno"? Hoy se ignora.
4. [NEEDS CLARIFICATION] Valor correcto de `subsidiaria`.
5. [NEEDS CLARIFICATION] Para producción: opción A (token por usuario desde el backend) u opción B
   (intermediario que guarda las credenciales de servicio).
6. El mapa rol → pantallas vive en la app (`RolePermissions`): cambiarlo requiere publicar versión.
   Para hacerlo dinámico, el backend debería devolverlo.

## Criterios de éxito

- SC-001: Un usuario real inicia sesión contra Desa en el Samsung y ve las pantallas de su rol.
- SC-002: `flutter test --exclude-tags live` y `flutter test test/live` pasan.
- SC-003: Ninguna credencial aparece en git (`git grep` sin coincidencias).
