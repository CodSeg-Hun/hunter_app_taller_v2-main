# Casos de prueba por pantalla — Hunter Taller (ApiTaller Desa)

Datos verificados en Desa el **05/11/2026**. Marca `[x]` en **OK** si pasa; si falla, anota en
**Notas** lo que salió (mensaje, captura o respuesta del servidor).

**Leyenda:** ✍️ = escribe en Desa (usar solo los datos indicados) · 🟡 = conectado pero aún sin
probar · ❌ = no conectado (datos de ejemplo).

## Antes de empezar

| | |
|---|---|
| Celular | A56 o A24 con la APK **debug** contra Desa. Revisar con el ícono **ⓘ** del login: "Ambiente: ApiTaller Desa" |
| Red | **Datos móviles** o Wi-Fi corporativa. La Wi-Fi **"ClienteHunter" no llega al servidor** (puerto 9444) |
| Usuarios | Supervisor **`PNAVAR`** (usuarioId 1617, UsuarioNet 2650, rol S) · Técnico **`halay`** (HECTOR ALAY, 1161 / 2402, rol T). Subsidiaria **Ecuador** |
| Ver lo enviado | Cada POST abre **"JSON a enviar"** (Copiar / Cancelar / Enviar) y luego **"Respuesta del servidor"** |
| Seguimiento | Conectar por USB para ver las llamadas `[API]` en la consola |

---

## 1. Login

| # | OK | Pasos | Esperado | Notas |
|---|---|---|---|---|
| L1 | [ ] | Tocar el ícono **ⓘ** (arriba a la derecha) | Versión 0.1.0 (compilación 1), Ambiente ApiTaller Desa, Modo debug, fecha de instalación | |
| L2 | [ ] | `PNAVAR` + clave + Ecuador → Iniciar sesión | Entra como supervisor: Recepción, Asignación, Chequeos, Calidad, Salida | |
| L3 | [ ] | `halay` + clave + Ecuador | Entra como técnico: solo Recepción y Chequeos | |
| L4 | [ ] | `PNAVAR` + clave equivocada | "CLAVE INCORRECTA" (o el mensaje del servidor) y no entra | |
| L5 | [ ] | Usuario inexistente `NO_EXISTE` | "Usuario o contraseña incorrectos" / mensaje del servidor | |
| L6 | [ ] | Usuario y clave vacíos | "Ingresa usuario y contraseña" sin llamar al API | |
| L7 | [ ] | Combo Subsidiaria | Lista **fija**: Ecuador, Colombia, Perú, Chile (con bandera) | |
| L8 | [ ] | Cerrar sesión (ícono arriba a la derecha) → Confirmar | Vuelve al login | |

## 2. Recepción (supervisor)

| # | OK | Pasos | Esperado | Notas |
|---|---|---|---|---|
| R1 | [ ] | Filtros → OS `1025141913` → Buscar | 1 resultado (pendiente de recepción) con cliente y vehículo | |
| R2 | [ ] | OS `1025141883` | Sin resultados: ya tiene recepción | |
| R3 | [ ] | OS `1099999999` | Sin resultados: no existe | |
| R4 | [ ] | Abrir R1 → pestaña **Accesorios** | Lista de accesorios del API | |
| R5 | [ ] | Pestaña **Fotos** → agregar fotos | Contador "Faltan N fotos" baja | |
| R6 | [ ] | **Finalizar recepción** | Ventana **"JSON a enviar"** de `GuardaRecepcionNuevo` → pulsar **Cancelar** | |

> ⚠️ **No pulses Enviar en R6:** la OS 1025141913 es la única sin recepción en Desa.

## 3. Asignación de Técnico (supervisor) ✍️

| # | OK | Pasos | Esperado | Notas |
|---|---|---|---|---|
| A1 | [ ] | Abrir la pantalla | Combo Taller (7) con el taller del login; técnicos (18 + SIN ASIGNAR) | |
| A2 | [ ] | Filtros → tocar **Orden Servicio** (teclado numérico) | **Sin franja amarilla**; el panel se desplaza | |
| A3 | [ ] | OS `1025141803` → Buscar | 1 tarjeta, **4 O/T** | |
| A4 | [ ] ✍️ | **OT0000172340** → técnico **HECTOR ALAY** → Grabar → revisar JSON → **Enviar** | JSON con `opcion 8`, `usuario 2650`, `grupo` = familia; respuesta **HTTP 200** con `CODIGO …`; la lista se recarga con HECTOR | |
| A5 | [ ] ✍️ | Botón **Todas** → HECTOR + *Fuera Taller* → Enviar | JSON con **4 cuerpos**, `tallerFuera: S`; 4 respuestas; las 4 O/T con HECTOR | |
| A6 | [ ] ✍️ | Una O/T → **SIN ASIGNAR** → Enviar | JSON `tecnico: 0`, `tallerFuera/Ciudad: N`; la O/T vuelve a Sin asignar | |
| A7 | [ ] | Sin OS, fecha **19/10/2026** + taller **GUAYAQUIL VERNAZA** | OS1025141913 | |
| A8 | [ ] | Igual que A7 + marcar **O/S Recepcionada** | Desaparece (no tiene recepción) | |
| A9 | [ ] | Taller **TODOS LOS TALLERES**, sin OS | "No hay O/Trabajo…" (pendiente backend) | |
| A10 | [ ] ❌ | Escribir **Comentario Técnico** y grabar | El comentario **no** va en el JSON (el DTO no tiene campo) | |

## 4. Chequeo › Chequeos

| # | OK | Usuario | Pasos | Esperado | Notas |
|---|---|---|---|---|---|
| C1 | [ ] | PNAVAR | Abrir la pestaña | Combo Técnico con TODOS primero; empieza en NAVARRETE | |
| C2 | [ ] | PNAVAR | Técnico **LUIS GORDILLO** + fecha **18/08/2026** | OS1025141864 (OT0000172371) | |
| C3 | [ ] | PNAVAR | Técnico **HECTOR ALAY** + OS `1025141803` | Las 4 O/T (con HECTOR después de A4/A5) | |
| C4 | [ ] | halay | OS `1025141803` | Combo bloqueado en HECTOR; aparecen las O/T | |
| C5 | [ ] | PNAVAR | **TODOS LOS TÉCNICOS** + una fecha | Vacío (pendiente backend) | |

## 5. Chequeo › Novedad

| # | OK | Pasos | Esperado | Notas |
|---|---|---|---|---|
| N1 | [ ] | Fecha **19/10/2026** + taller **GUAYAQUIL VERNAZA** | OS1025141913 (OT0000172551) | |
| N2 | [ ] | Combo **Novedad** de la tarjeta | 19 novedades del catálogo | |
| N3 | [ ] ❌ | **Grabar** | Aviso "no se envió nada" (sin método todavía) | |

## 6. Chequeo › Recepción del técnico 🟡 ✍️

| # | OK | Pasos | Esperado | Notas |
|---|---|---|---|---|
| T1 | [ ] | Chequeos → OS `1025141803` → **OT0000172340** → Aceptar | Pantalla "Recepción de Taller" | |
| T2 | [ ] ❌ | Ver el recuadro del PDF | Recuadro de muestra (el visor aún no está conectado) | |
| T3 | [ ] | Grabar sin elegir Con/Sin Novedad | "Selecciona Con Novedad o Sin Novedad" | |
| T4 | [ ] ✍️ 🟡 | **Con Novedad** + comentario "prueba" → **Grabar** → **Enviar** | JSON de `RecepcionDocumentoTecnico` (`opcion 7`, `comentario`, resto vacío) → **anotar la respuesta del servidor** → *Continuar al chequeo* | |

## 7. Chequeo › Formulario ✍️

| # | OK | Pasos | Esperado | Notas |
|---|---|---|---|---|
| F1 | [ ] | Abrir desde T4 (OT0000172340) | Barra de carga (~10 s) y pide **permiso de ubicación** | |
| F2 | [ ] | Panel "Datos generales" | Latitud/Longitud **reales** (o "Sin ubicación" si se niega el permiso) | |
| F3 | [ ] | Pestañas **Vehículo** y **Cliente** | Datos de `ConsultaOrdenes` opción 1 (incluye **Año**) | |
| F4 | [ ] | Pestaña **Dispositivo** | Tipo 001 (LoJack): Activación, Respuesta, Number Box y **Ubicación editable**; tipo 002: Vid, Ip, Sim… Estado visible/bloqueado según `accion` (001 = bloqueado) | |
| F5 | [ ] | Pestaña **Ordenes** | Estado O/T, grupo, fecha de trabajo; combo Estado (ASIGNADO… FINALIZADO) | |
| F6 | [ ] | Pestaña **Servicios** | Servicios reales de la orden (Sí/No) | |
| F7 | [ ] | Pestaña **Motivo** | Al final: "Sin incidencias registradas" | |
| F8 | [ ] | Comentario + Estado FINALIZADO + 3 "Datos Correctos" + 1 foto | Avance **100 %** | |
| F9 | [ ] | Finalizar sin los 3 "Datos Correctos" | Aviso "Confirma Datos Correctos en…" | |
| F10 | [ ] ✍️ 🟡 | **Finalizar chequeo** → revisar JSON → **Enviar** | JSON de `Grabatrabajos` con estados en **código**, `idtecnico`/`idsupervisor` de Netsuite, `ubicacion` del dispositivo, GPS real; vacíos `servicio`, `servcomentario`, `sensors` → **anotar la respuesta del servidor**; espera hasta 2 min; al grabar vuelve al listado, **repite la consulta** y avisa: «Chequeo registrado» (la O/T ya no aparece → búsqueda limpia) o «No se chequeó correctamente» (sigue apareciendo → filtros intactos) | |
| F11 | [ ] ✍️ | Imagen → **Enviar fotos** | `POST /ImagentoServer` por foto (origen `CHE`, UsuarioNet) y luego `GET /EnviarEmailFoto` | |
| F12 | [ ] ✍️ | Motivo → elegir + **Comentario** → **Enviar** | `GET /GrabaIncidencia` con `id2` = comentario; sin comentario avisa | |
| F13 | [ ] | Abrir la O/T sin señal | *Finalizar chequeo* deshabilitado con el motivo; *Reintentar* lo habilita | |

## 8. Control de Calidad ❌ y Salida de Vehículos ❌

**Ocultas por ahora (09/11/2026):** comentadas en `lib/screens/app_sections.dart` (imports y
`AppSections.all`). La barra muestra solo Recepción, Asignación y Chequeos.

| # | OK | Pasos | Esperado | Notas |
|---|---|---|---|---|
| Q1 | [ ] | Barra inferior | **No** aparecen Calidad ni Salida | |

---

### Después de probar

- Anotar en **Notas** la respuesta de **T4** y **F10**: es la primera vez que se envían.
- Restaurar los datos si hace falta: en Asignación, dejar las O/T de prueba como estaban.
