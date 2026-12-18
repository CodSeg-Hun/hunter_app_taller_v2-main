# Tareas: 007-chequeo-consultas

Leyenda: `[x]` hecho y verificado · `[ ]` pendiente · `[B]` bloqueado por pregunta abierta.

## v1 — Consultas (27/10/2026)

- [x] T001 Spec y contrato `chequeo-consultas.openapi.yaml` (desde el código Android del usuario)
- [x] T002 Prueba real en Desa: `ConsultaData` (técnico 0 y 2650, jul–oct 2026: vacío),
  `ConsultatecnicoAsignar` opción 2, `ConsultasGeneralesNetsuite` opción 6
- [x] T003 Pruebas: parámetros de `ConsultaData` (OS solo dígitos / `"0"`, fechas, técnico)
- [x] T004 Pruebas: filtro Técnico por rol (TODOS primero, por defecto él mismo, técnico = `UsuarioNet`)
- [x] T005 Pruebas: catálogo de Novedades (códigos con descripción repetida)
- [x] T006 `ApiTallerRepository`: `fetchTecnicosChequeo`, `fetchChequeos`, `fetchNovedadesChequeo`;
  modo demo con datos de ejemplo
- [x] T007 Pantalla: Chequeos y Novedad contra el API, error con *Reintentar*, *Grabar* y *Trabajar*
  sin envío
- [x] T008 `flutter test --exclude-tags live` en verde (187/187; 22 nuevas en `test/chequeo_test.dart`)
- [x] T009 Buscar OS de prueba en Desa (día a día 01/01–27/10/2026): 18 OS →
  `casos-prueba.md` (en git, commit `ca3357f`)
- [ ] T010 Revisión del usuario en Chrome con `casos-prueba.md` (en git, commit `ca3357f`) /
  `datos-prueba.txt` (SC-002 a SC-005)
- [x] T011 Verificar la fila de `ConsultaData` con una O/T asignada (OS1025141883, técnico 2620):
  preguntas 2 y 3 resueltas; `tecnico=0` vacío (pregunta 8)

## Otra spec — Guardado (en espera)

- [B] Guardar novedad y guardar el chequeo (las pantallas originales ya abren con la O/T del API)

## v2 — Grabar novedad (05/11/2026)

- [x] T012 Novedad › *Grabar* → `GET /GrabaIncidencia` (escribe): `id1` = código de la novedad,
  `id2` = texto de **Observación** (corregido por el usuario), `ordenServicio` = **id interno** (`idOrdenServicio`, 3465123; corregido por el usuario), `usuario` =
  UsuarioNet, `latitud`/`longitud` = GPS **invertidas** (el servicio las espera al revés, 06/11/2026), `turnoId` = 0, `subsidiaria`. Android:
  `Graba_incidencia(código, texto, getOrdenNetsuite(), getUsuarioNetsuite(), lat, lon, 0)`.
  Ventana JSON antes y respuesta del servidor después. 
- [x] T013 Probado en el A56 (06/11/2026): OS 3465226, novedad 16 "PRUEBA DESDE APP" → HTTP 200
  `[{"RESULTADO":"MOTIVO GRABADO CON EXITO"}]`. Tras grabar: aviso verde/rojo y filtros limpios si se guardó.
