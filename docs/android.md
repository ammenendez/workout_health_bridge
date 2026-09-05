# Android integration / Integração Android

Use Health Connect, never Google Fit. The app minimum is API 26, but that is not a claim
that Health Connect exists on every API 26 device: call `isAvailable()`. Use compileSdk 36.
The bundled health currently resolves `androidx.health.connect:connect-client:1.2.0-alpha02`;
this upstream prerelease dependency needs review before a stable production release.

A instalação do aplicativo exige API 26+. A leitura depende da disponibilidade real do
Health Connect, incorporado no Android 14+ ou instalado nas versões anteriores suportadas.

## Manifest and activity

Copy only permissions for enabled features into the host's main AndroidManifest:

```xml
<uses-permission android:name="android.permission.health.READ_EXERCISE" />
<uses-permission android:name="android.permission.health.READ_DISTANCE" />
<uses-permission android:name="android.permission.health.READ_SPEED" />
<uses-permission android:name="android.permission.health.READ_HEART_RATE" />
```

Optional mappings / Mapeamentos opcionais:

| Data | Permission |
| --- | --- |
| Active kcal | `android.permission.health.READ_ACTIVE_CALORIES_BURNED` |
| Steps and steps cadence | `android.permission.health.READ_STEPS` |
| Elevation gain | `android.permission.health.READ_ELEVATION_GAINED` |
| Historical reads | `android.permission.health.READ_HEALTH_DATA_HISTORY` |
| Background reads | `android.permission.health.READ_HEALTH_DATA_IN_BACKGROUND` |

Route access uses exercise read authorization plus the platform's per-session consent
contract. The adapter does not claim that session permission grants another app's route.
For provider versions exposing an additional route permission, follow that SDK/provider's
requirements. Do not add GPS capture or write permissions just to read stored distance.
This library does not capture GPS or use Activity Recognition sensors.

Use `FlutterFragmentActivity` as the main activity, add the Health Connect package query,
permissions rationale intent and Android 14 permission-usage activity alias. The
[example manifest](../example/android/app/src/main/AndroidManifest.xml) is a complete
minimal reference. Its activity always shows the privacy explanation, including when
opened from system permission screens.

## Reading and routes

All native session/metric pages are drained until pageToken is null/empty. Records preserve
DataOrigin's package name; an application display name such as “Garmin Connect” may not
be available. Session reads do not automatically read other metric types. The Dart layer
associates metrics by full interval containment and matching origin.

As páginas são percorridas pelo código nativo do fork. A origem pode aparecer como nome
do pacote Android. Métricas parcialmente sobrepostas ou de outro aplicativo não são somadas.

Routes are separate and may return `consentRequired`. Call `requestWorkoutRoute(id)` only
from an explicit foreground user action. The native contract result is used directly;
per-session consent is not assumed to grant permanent access. No prompt runs during sync.

## History and background

Health Connect's default historical boundary is based on the initial permission grant.
Because this library does not persist grant time, it conservatively requires history
permission for requests beginning more than 30 days before now. It never silently clamps
requested dates. `historyPermissionRequired` means the host must request expanded access
or choose a recent period. The actual provider remains authoritative.

O bloqueio preventivo de 30 dias pode ser mais restritivo que o limite real do provedor.
Para períodos antigos, declare a permissão de histórico e chame `requestHistoryPermission()`.
Segundo plano é separado: declare a permissão e use `requestBackgroundPermission()`;
a biblioteca não cria agendamentos.

Sources: [read data](https://developer.android.com/health-and-fitness/health-connect/read-data),
[route contract](https://developer.android.com/reference/androidx/health/connect/client/contracts/ExerciseRouteRequestContract).
