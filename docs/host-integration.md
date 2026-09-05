# Future host integration proposal / Proposta de integração futura

This is a proposal only. No private app, backend route, database or planned-workout model
is included in the package. Do not implement a production integration before validating
real reads on Android/iOS and resolving the bundled dependency's release strategy.

Esta proposta não implementa integração. Identidade de alunos, clubes, professores,
planos de treino, autenticação, endpoints e regras de associação continuam privados.

## Dependency

For an isolated local pilot, add `path: ../workout_health_bridge`. For a future Git-based
release, use the public repository URL and an immutable reviewed commit/tag after its
transitive dependency distribution is finalized; no remote URL or release exists yet.
Do not commit machine-specific absolute paths. A published package should use a compatible
semantic version constraint. See [release preparation](releasing.md).

## Consent and reading

Explain which data the feature reads and whether the host sends it to its own backend.
Request read authorization from an explicit user action; route and background are separate
opt-ins. Display iOS unknown status accurately. Persist consent decisions only in the host's
appropriate private storage. Recheck platform authorization on each import.

Request a bounded recent period first. For Android incremental imports follow
[background-sync.md](background-sync.md), including deletions and token expiry. For iOS,
refresh a recent overlapping period. Handle missing metrics and warnings before presenting
an imported workout as complete.

## Backend idempotency and transport

The host serializes `workout.toJson()` and uses its existing authenticated API client.
The library never knows API URLs, credentials, user IDs or request headers. Validate the
schema and limits server-side; a client JSON payload is not trusted just because it came
from this library.

Use a server uniqueness constraint scoped to the authenticated athlete, platform,
applicationId and externalId. Upsert repeated imports transactionally. Device/provider
identity and reimport behavior require validation; do not use timestamps alone as a unique
key. Preserve alternative source IDs when reconciling mirrored workouts. A metric deletion
is not automatically a workout deletion.

Save the checkpoint only after server acknowledgment. Retries should be safe. Avoid
request-body logging in API middleware and crash reporting. Backend persistence, retention,
access control and deletion remain host responsibilities.

## Match planned training

Compare date/time, activity type, duration and distance against the athlete's planned
session as candidates. Do not automatically associate solely on calendar date when multiple
runs exist. Present ambiguous candidates for athlete confirmation; preserve the imported
raw identity independently from the private planned-workout ID.

A associação ao treino planejado pertence ao domínio privado: use critérios explícitos,
respeite múltiplas corridas no dia e peça confirmação quando houver ambiguidade. Nenhuma
regra de plano, clube ou aluno deve entrar nesta biblioteca pública.

Android and iOS both produce schema v1 RunningWorkout. Platform differences remain optional
fields, route/access states and diagnostics, not separate backend payload shapes. The host
owns upload, authentication, student consent UI, scheduling, checkpoint persistence and
planned-workout matching.
