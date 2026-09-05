# Permissions / Permissões

Permission reports are per `WorkoutDataType`: `granted`, `denied`, `unknown`, `unsupported`.
Requesting authorization does not prove every requested type was granted. Reads recheck
permission, tolerate optional failures and attach safe warning codes to the workout.
Session permission is required. `unknown` is eligible for an attempted read.

Os estados são por tipo. A leitura verifica novamente as permissões; falhas em métricas
opcionais não apagam a sessão e ficam em `metadata.warnings`. Falta de autorização da
sessão gera erro. Um resultado vazio não significa necessariamente ausência de dados.

The public enum is independent of `health.HealthDataType`. Only read access is requested.
`defaultDataTypes` contains session, distance, speed and heart rate. Calories, steps,
Android cadence/elevation gain and routes require an explicit selection by the host.
Recorded laps use session permission. Elevation samples can come from an authorized route.
Unsupported types are reported, never silently substituted (e.g. walking speed for running).

O aplicativo deve explicar finalidade e tipos antes da interface do sistema. Não solicite
rotas ou segundo plano apenas porque estão disponíveis. Para revogar, direcione a pessoa
aos ajustes de permissões do Health Connect ou à área do aplicativo no Saúde do iOS.

HealthKit deliberately does not reveal read denial. Success from its authorization UI
means the flow completed; it does not imply that reads were granted. No inference based
on empty samples can reliably distinguish denial from no data. [Apple authorization](https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data)

No iOS, `unknown` é esperado. A permissão do sistema não substitui a autorização informada
sobre qualquer envio posterior a servidores. Consulte [privacidade](privacy.md).
