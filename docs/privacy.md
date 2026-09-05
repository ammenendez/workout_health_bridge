# Privacy and non-collection policy / Privacidade e não coleta

**The library and this demonstration do not collect data for their maintainers.**
They read and transform health data locally at the host's request. They have no health
upload endpoint, network client, telemetry, analytics, permanent workout cache or hidden
background job. No personal data, heart rate, route coordinates or identifiers are printed
by the bridge or the audited dependency. Returned models intentionally contain the health
data the host asked for; they are not anonymized.

**A biblioteca e a demonstração não coletam dados para seus mantenedores.** A leitura e
a transformação ocorrem localmente, por solicitação do aplicativo. Não há envio para
servidores, telemetria, cache permanente de treinos ou trabalho oculto em segundo plano.
O JSON retornado contém dados de saúde e não deve ser tratado como anônimo.

The host controls whether it keeps models, stores a checkpoint or sends JSON elsewhere.
Those actions are outside this package. In-memory permission selections and bounded
failure-code sets disappear with the bridge instance. The example only displays data
in its UI; opening JSON is explicit. No copy-to-clipboard or automatic file export occurs.

O aplicativo hospedeiro é responsável por explicar a finalidade, solicitar as autorizações
necessárias, respeitar revogações e definir retenção, proteção, exclusão e eventual envio
conforme a legislação aplicável, incluindo a LGPD. A autorização do sistema operacional
não equivale, por si só, a autorização para envio ou uso secundário. Dados de saúde são
classificados como dados pessoais sensíveis pela [LGPD](https://www.planalto.gov.br/ccivil_03/_ato2015-2018/2018/lei/l13709.htm).

Host applications must provide their own accurate privacy notice and consent flow, and
handle health data in accordance with applicable law, including Brazil's LGPD when relevant.
They must not claim this library's no-upload policy covers their own backend behavior.

Use only synthetic fixtures when contributing. Do not put real workouts in issues,
crash reports, screenshots or CI artifacts. `WorkoutBridgeException` exposes a code only;
its original native error is deliberately not attached. Static privacy checks are a
regression aid; inspect device logs and dependency changes before each production release.

The underlying operating systems and health providers have their own behavior and policies.
This document describes the library, not a claim that the operating system collects nothing.
There is no configurable persistent storage implementation in version 0.1.0.
