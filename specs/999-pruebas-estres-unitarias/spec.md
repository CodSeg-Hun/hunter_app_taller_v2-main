# Especificación: Pruebas de estrés y unitarias

| Campo | Valor |
|---|---|
| Id | 999-pruebas-estres-unitarias |
| Rama | por definir (al momento de trabajarla) |
| Estado | **Backlog — se trabaja AL FINAL**, después de todas las specs funcionales (pedido del usuario, 20/10/2026) |
| Versión | 0.1 (20/10/2026) |

> El número 999 indica el orden: esta spec va **última de todas**. No se implementa nada hasta que
> las specs funcionales (incluida la 005 de fotos) estén cerradas.

## Contexto

Cada spec funcional ya trae sus propias pruebas unitarias y de widget (99 al 20/10/2026, con
`flutter test --exclude-tags live`). Esta spec agrega una capa transversal:

1. **Estrés / carga del API** (ApiTaller), para conocer los límites antes de producción.
2. **Revisión de la suite unitaria completa**: cobertura, huecos entre specs y pruebas de regresión.
3. **Rendimiento de la app** en un dispositivo real de gama media (Samsung A24).

## Alcance (borrador)

| # | Elemento | Herramienta propuesta |
|---|---|---|
| A1 | Carga y estrés de endpoints de **lectura**: `LoginTaller`, `ConsultaRecepcion`, `ConsultaAccesorio` | **k6** (scripts versionados en `specs/999-…/perf/`) o `postman performance run` |
| A2 | Escrituras (`GuardaRecepcionNuevo`, fotos) solo contra un **mock** o un ambiente dedicado | k6 / Postman contra mock |
| A3 | Cobertura de la suite unitaria y de widget; cerrar huecos | `flutter test --coverage` + `lcov` |
| A4 | Rendimiento de la app en el **A24** (arranque, búsqueda, apertura del detalle, memoria) | Flutter DevTools con `flutter run --profile` |
| A5 | Ejecución automática de la suite (opcional) | CI (GitHub Actions u otro) |

## Reglas (no negociables)

- **Autorización previa** del responsable de ApiTaller antes de cualquier prueba de estrés, incluso
  en Desa: es un servidor compartido.
- **Nunca** estresar endpoints que crean registros reales (`GuardaRecepcionNuevo`, fotos) contra
  Desa o producción.
- El token se pide **una vez** por ejecución (`setup()`), no en cada iteración.
- Credenciales y tokens fuera de los scripts y de git (`config/*.json`, variables de entorno).
- Carga progresiva: empezar con 5–10 usuarios virtuales y subir por etapas.

## Preguntas abiertas (para cuando se trabaje)

1. ¿Qué carga esperada hay en producción? (talleres, recepciones por hora, usuarios simultáneos)
2. ¿Umbrales aceptables? Propuesta inicial: p95 < 2 s y < 1 % de errores.
3. ¿Hay un ambiente dedicado para pruebas de carga, o solo Desa en un horario acordado?
4. ¿Cobertura mínima de la suite? Propuesta: 80 % en `lib/repositories` y `lib/state`.
5. ¿Se quiere CI en esta etapa?

## Criterios de éxito (borrador)

- SC-001: Informe de carga con p50/p95/p99 y tasa de errores por endpoint, con autorización registrada.
- SC-002: Cobertura medida y huecos cerrados según el umbral acordado.
- SC-003: Métricas de rendimiento de la app en el A24 (arranque y flujos de Recepción).
