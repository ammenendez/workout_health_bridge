# Background and incremental sync / Sincronização

The library neither schedules jobs nor stores checkpoints. A host owns scheduling,
secure persistence, retries, retention and any upload. Grant foreground permissions
first. Background readers must pass `dataTypes` explicitly because bridge instances
retain their requested types only in memory.

A biblioteca não agenda tarefas nem salva tokens. O aplicativo hospedeiro gerencia
agendamento, armazenamento seguro, tentativas e envio. Passe `dataTypes` explicitamente
em uma nova instância ou isolate; isso verifica permissões sem abrir a interface do sistema.

## Android

Declare `READ_HEALTH_DATA_IN_BACKGROUND` only if background reading is enabled, then call
`requestBackgroundPermission()` from a foreground user interaction. False means the feature
or authorization is unavailable. Use host-owned WorkManager or an equivalent scheduler;
execution time is controlled by Android. Never request route consent from a worker.

For incremental imports:

1. Create a changes token **before** taking the initial period snapshot, to avoid losing
   updates between snapshot and token creation. Include every metric type being imported.
2. Read the snapshot, then drain changes while `hasMore` is true. Check `expired` before
   using a page. Repeated tokens must abort the host loop rather than spin forever.
3. Re-read `updatedIds` with `getWorkoutById` to obtain a complete normalized workout.
4. `deletedIds` are raw Health Connect record IDs, not necessarily workout IDs. Match them
   against the host's import inventory. Never delete an arbitrary workout for a metric ID.
5. When `metricsChanged` is true, reconcile affected periods. This version deliberately
   signals the need to refresh rather than claiming every metric change maps to one session.
6. Persist the next token only after the page's updates/deletions have been applied
   successfully. If an upload is required, commit the checkpoint after server acknowledgment.
7. On token expiry, permission changes or reinstall, create a fresh token and reconcile
   a bounded snapshot. An empty or denied query must not be interpreted as mass deletion.

No token is stored by the bridge. `getChanges` exposes one page; it does not acknowledge
or commit it. Tokens are opaque and should not appear in logs. Read-page pagination is
handled inside the native adapter; changes pagination belongs to the host.

O hospedeiro deve aplicar páginas de forma idempotente, detectar token repetido e salvar
o checkpoint apenas depois da confirmação das operações. Exclusões de métricas exigem
reconciliação; elas não autorizam excluir um treino inteiro. Tokens expirados exigem
nova leitura limitada. Revogação de permissão não equivale a exclusão do histórico.

## iOS

HealthKit anchored queries and observer background delivery are not implemented here.
Changes APIs return null on iOS. Refresh a recent overlapping time window when the host
is allowed to run. Add native HKObserverQuery/HKAnchoredObjectQuery in a future adapter
before promising incremental deletion support. Scheduling and protected-data availability
prevent guarantees about exact execution times.

No iOS, use reconsulta por período com sobreposição. Não há suporte a anchors/exclusões
incrementais nesta versão. A biblioteca não habilita execução em segundo plano.

[Health Connect synchronization reference](https://developer.android.com/health-and-fitness/health-connect/sync-data).
