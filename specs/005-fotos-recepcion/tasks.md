# Tareas: 005-fotos-recepcion

Leyenda: `[x]` hecho y verificado · `[ ]` pendiente · `[B]` bloqueado por pregunta abierta.

## v1 — Envío bloqueante (21/10/2026, reemplazado por v2)

- [x] T001 Spec y contrato `fotos-recepcion.openapi.yaml`
- [x] T002 Prueba real con la OS 3461846: JSON aceptado; tiempos medidos
- [x] T003 `enviarFoto`, timeout por llamada (60 s), validación estricta de `cODIGO`
- [x] T004 Regla: todas las fotos, solo la fallida se reintenta (122/122)

## v2 — Envío en segundo plano con cola persistente

- [x] T005 Pruebas de `ColaEnvios`: orden fotos→guardar, solo fallidas, límite de 60 s, guardar sin la faltante, avisos, reintentos con esperas, "Fallida" + *Reintentar*, error de guardado sin reenviar fotos
- [x] T006 Pruebas de persistencia: la cola se guarda y se reanuda (almacén en archivos y en memoria)
- [x] T007 `enviarFoto` con los datos guardados en la recepción (sin depender de la sesión)
- [x] T008 `ColaEnvios` + almacenes; reanudar al abrir la app
- [x] T009 UI: *Enviar* encola; aviso "Recepción en envío"; indicador y lista con *Reintentar*; avisos
- [x] T010 `flutter test --exclude-tags live` en verde (128/128). La prueba de persistencia destapó y corrigió una condición de carrera al pedir una corrida mientras otra terminaba
- [~] T011 Prueba en el A24: caso normal OK (3 fotos en ~1,3 s; guardado: timeout a 15 s y reintento OK). Faltan sin señal y cerrando la app
- [x] T013 Timeout de `GuardaRecepcionNuevo` a 90 s (hallazgo de T011)
- [x] T014 Pruebas de no duplicar (HU-7): ya registrada → no reenvía; timeout → verificación → no reenvía; consulta falla → no envía; espera ≥ 60 s
- [x] T015 `recepcionYaRegistrada` (ConsultaRecepcion) + verificación en `ColaEnvios` — 136/136; sin la verificación las pruebas del duplicado fallan
- [B] T012 Preguntas abiertas 3, 5, 6, 8, 9; confirmar 7 con backend

## v3 — Un intento por foto, esperar todas las respuestas (21/10/2026)

- [x] T016 Pruebas: N respuestas antes de guardar; fotos con error → advertencia y manual; sin verificación; guardado ambiguo → "Por confirmar" sin reintento; sin conexión → reintento automático; *Ya está registrada*
- [x] T017 `ApiException.sinEnviar` (la petición no salió del teléfono)
- [x] T018 `ColaEnvios` v3; quitar `recepcionYaRegistrada`
- [x] T019 Indicador: estados y acciones (*Reintentar*, *Ya está registrada*)
- [x] T020 `flutter test --exclude-tags live` en verde (142/142)
- [ ] T021 Probar v3 en el A24 (OS no recepcionada; sin señal; *Por confirmar*)

## v4 — Envío en línea con animación (21/10/2026; reemplaza v2/v3)

- [x] T022 Pruebas de `EnvioRecepcion` en línea: orden, N respuestas, sin reintentos, fotos con error, guardado sin conexión / ambiguo, reenvío manual sin repetir fotos
- [x] T023 Pruebas de widget de la ventana "Enviando recepción" (pasos, éxito, advertencia, error)
- [x] T024 Retirar la cola (`ColaEnvios`, almacenes, indicador, `path_provider`, avisos en `MainShell`)
- [x] T025 `EnvioRecepcion` + ventana de envío con animación
- [ ] T026 Probar en el A24
- [x] T027 Máximo 10 fotos; comentario de foto i → `novedadA`…`novedadJ`; Novedades de Accesorios se juntan en `novedad`
- [x] T028 `flutter test --exclude-tags live` en verde (138/138)
