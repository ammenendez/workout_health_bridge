# iOS integration / Integração iOS

The bridge targets iOS 16+ to support HealthKit running-speed quantities. Full Xcode and
CocoaPods are required for the current example. Its native code has not been fully built
in the initial local environment; parsing is not a substitute for linking or device tests.

A biblioteca usa HealthKit e exige iOS 16+. Complete o Xcode e instale CocoaPods antes
de validar o exemplo. O build iOS está definido no CI, mas sua execução remota depende
da criação/publicação autorizada do repositório.

1. Add HealthKit under Xcode → Signing & Capabilities.
2. Include `com.apple.developer.healthkit = true` in the app entitlements and associate
   the entitlement file with each build configuration.
3. Add the read-purpose string to Info.plist:

```xml
<key>NSHealthShareUsageDescription</key>
<string>Read running workouts you choose to view on this device. No data is uploaded.</string>
```

`NSHealthUpdateUsageDescription` describes writing data. This bridge requests no write
access, so the example does not add it. A host that separately writes HealthKit data must
provide its own write-purpose description. Background delivery also needs separate host
configuration and is not enabled by this library.

A descrição deve corresponder ao comportamento real do aplicativo. Se ele enviar dados
para um servidor, não copie a frase “No data is uploaded” sem adaptá-la e obter autorização.

Workouts, distance, heart rate, active kcal and steps use the audited health adapter.
`runningSpeed` is mapped explicitly; `walkingSpeed` is never substituted. Native details
read workout duration, recorded lap intervals and elevation-ascended metadata when present.
Routes are queried through the HealthKit relationship to the workout and every route-series
batch is consumed; third-party routes need not contain our metadata keys.

A duração ativa vem de `HKWorkout.duration`; a duração decorrida é início–fim. Voltas sem
distância preservam `distanceMeters: null`. Cadência de corrida não é inventada a partir
de passos. A leitura independente de cadência iOS permanece não suportada.

HealthKit does not expose read-denied status; permission reports use `unknown`. Locked
protected data or query failures are not proof of an empty history. Per-type failures
produce safe warnings; session failures produce a typed error. iOS anchored-query changes
and background observers are not implemented; use an explicit recent-period refresh.

Sources: [HealthKit setup](https://developer.apple.com/documentation/healthkit/setting-up-healthkit),
[authorization](https://developer.apple.com/documentation/healthkit/authorizing-access-to-health-data),
[running speed](https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/runningspeed).
