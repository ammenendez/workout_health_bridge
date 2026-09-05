# Architecture / Arquitetura

`lib/workout_health_bridge.dart` is the public entry point. Models are implemented under
`src/models` and exported intentionally. Advanced adapters can implement WorkoutPlatform
using RawWorkout and MetricRecord; these transport objects are not the normalized JSON API.

| Layer | Responsibility |
| --- | --- |
| `platform` | Audited health adapter and injectable transport boundary |
| `permissions` | Per-type readable-state policy, including iOS unknown |
| `readers` | Session selection and safe page-token traversal |
| `normalization` | Origin/interval association, unit conversion, missing-data semantics |
| `calculations` | Speed, pace, conservative integration and calculated splits |
| `deduplication` | Exact identity deduplication of sessions and series samples |
| `diagnostics` | Safe capability, permission and failure-code reports |
| `models` | Immutable normalized values, JSON and validation |
| `android`, `ios` | Native session details and foreground/related route reads |

Modelos, normalização e cálculos não importam Flutter nem SDKs de saúde. O adaptador
traduz dados brutos; a biblioteca pública coordena permissões e leitura sem persistência.
A integração com backend pertence inteiramente ao aplicativo.

## Contract

- `getRunningWorkouts` selects session starts in `[start, end)`; a selected workout may
  finish after the search end and retains its full duration.
- `getWorkoutById` uses an ID scoped to the current device's health platform. It is not a
  globally unique user identity. Imported keys should include platform and application ID.
- Optional reads fail independently; check `metadata.warnings` before treating a workout
  as complete. A session failure throws WorkoutBridgeException with a payload-free code.
- `requestWorkoutRoute` returns a separate RouteResult; it does not mutate a previously
  returned immutable workout or persist the consent result.
- Android `historyAuthorized` indicates expanded read permission; iOS needs no equivalent
  permission, so true there is not evidence that all HealthKit history is accessible.
- PermissionReport and DiagnosticsReport contain no observed health samples. Diagnostics
  report supported types, not a guarantee that a manufacturer recorded those types.

## Normalization rules

All dates are UTC; the original numeric timezone offset is not currently retained. Source
contains `platform`, `application`, `applicationId` and optional `device`; Android package
names are preserved without a hard-coded manufacturer dictionary. IDs are not anonymized:
the JSON is health data intended only for the explicitly authorized host.

Time series retain timestamp, canonical unit, value, record ID and origin. Only metrics
fully contained in the session and from the same platform/application are eligible.
Cumulative records must cover the complete workout without overlap or gaps to serve as a
total. This conservative rule may leave distance/steps unavailable when providers aggregate
across session boundaries; it prevents quietly counting another activity.

Datas usam UTC e não preservam o deslocamento original nesta versão. Registros cumulativos
parciais não são somados como total oficial. A média de frequência cardíaca é média das
amostras disponíveis, identificada como `sampleMean`, não média ponderada por duração.

Recorded distance (including zero) wins over estimation. Speed integration requires the
first/last samples at session boundaries, strictly increasing times and gaps of at most
30 seconds. It integrates the piecewise-linear speed curve by trapezoids. No GPS-derived
distance is synthesized. Average speed uses elapsed duration; active duration is separate.
Pace is null for zero/unknown speed. Precision is preserved for presentation by the host.

Calculated laps solve each kilometer crossing against that same speed curve. The final
partial kilometer is included. They are marked `estimated`; native laps take precedence
and may have null distance. Route altitude samples preserve available elevation but do
not manufacture gain from noisy GPS. Recorded gain is used when supplied.

Duplicates use `(platform, applicationId, externalId)`. Series deduplication also includes
type and timestamp interval, preserving multiple samples sharing a parent record ID.
Different providers may mirror the same real workout under different IDs: those candidates
are intentionally retained for host reconciliation instead of automatically discarded.

## Native adaptations

The bundled health removes payload logging and host-device identifier lookups, preserves
fractional iOS workout totals, preserves Android DataOrigin and separates session reads
from permission-dependent metric totals. New mappings cover iOS runningSpeed and Android
StepsCadenceRecord/ElevationGainedRecord, including change events.

Kotlin supplies recorded laps and ExerciseRouteRequestContract consent. Swift supplies
HealthKit availability, active duration, lap intervals, ascent metadata and routes selected
by workout relationship. [Third-party patch](../third_party/health.patch) contains the
complete delta against the downloaded upstream version.
