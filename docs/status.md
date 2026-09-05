# Acceptance status / Estado da entrega

Local validation on 2026-09-05, with Flutter 3.41.7 / Dart 3.11.5:

| Check | Result |
| --- | --- |
| Dart static analysis with fatal infos | Passed |
| Formatting | Passed |
| Library unit/adapter tests | 42 passed |
| Dart library line coverage | 775/795 = 97.48%; minimum 90% |
| Example widget test (synthetic run + JSON dialog) | 1 passed |
| Android native foreground-consent test | 1 passed |
| Android debug APK | Built successfully |
| Native Swift syntax, bridge and bundled dependency | Parsed successfully |
| Full iOS compile/link and XCTest | Pending: complete Xcode/CocoaPods unavailable locally |
| Real Android Garmin/Health Connect import | Pending: no device connected |
| Real iOS HealthKit import | Pending: no device connected |
| Example installed/launched on a device or emulator | Pending: no device, AVD or iOS simulator available |
| Static privacy and dependency-hash checks | Passed |
| GitHub Actions | Configured, not remotely executed |
| Remote repository, commits, push, pub.dev release | None performed |

O pacote e o APK Android compilam, e o fluxo simulado do exemplo executou em teste de
interface. Isso não comprova leitura real de saúde nem execução instalada em um aparelho.
O Xcode local está incompleto, CocoaPods está ausente e não há imagens de emulador.
A validação iOS completa e os testes de interoperabilidade continuam pendentes.

## Required scenarios

The automated suite covers synthetic Garmin duration/distance/speed/heart rate; missing
distance; missing heart rate; multiple sessions; duplicates; km/h conversion; pace;
out-of-session metrics; partial permissions; unavailable Health Connect; missing route;
incomplete data; JSON serialization; pagination and repeated tokens; changes/deletions/
expiry. Additional cases cover origin isolation, invalid inputs, one-time route results,
read-only permission requests, unknown iOS read state and silent diagnostic errors.

Native read-page pagination is implemented in the dependency and compiled; the unit suite
exercises the adapter's page contract using simulated pages. It does not emulate Health
Connect's datastore or prove provider-specific paging behavior. The native Android test
checks the foreground requirement, not a live consent dialog. Swift syntax checks cannot
resolve HealthKit/Flutter SDK types or prove runtime behavior.

## Remaining limitations

- Health data written by manufacturers varies. No Garmin real-read claim is made by the
  synthetic fixture. A manufacturer may not export routes, pauses, cadence or distance.
- iOS cadence is not mapped; no synthetic cadence is inferred from steps. Android cadence
  and elevation gain are mapped. Elevation samples can come from authorized route altitude.
- Android active duration/pauses are not reconstructed; elapsed duration is explicit.
  iOS active duration comes from HKWorkout. Native laps may lack distance.
- iOS read grants/denials cannot be reliably distinguished; permission state is unknown.
  HealthKit anchors and background observers are not implemented.
- Android historical access is conservatively gated at now minus 30 days unless expanded
  history permission is granted. The provider's actual boundary is grant-time based.
- Distance estimation requires exact boundary coverage and at most 30-second sample gaps.
  Partially overlapping cumulative records are omitted, not proportionally invented.
- Heart-rate average is a sample mean, not a time-weighted or platform aggregate mean.
- Identical IDs are deduplicated within source/platform. Mirrored workouts with different
  IDs or sources remain for host reconciliation. Original timezone offsets are not retained.
- Large reads return lists and drain native pages in memory. Hosts should use bounded
  periods; no streaming/cancellation API is promised in 0.1.0.
- health's Android dependency currently uses Health Connect 1.2.0-alpha02. The locally
  patched health package must get a distribution strategy before pub.dev publication.

## Reproduce

From the repository root:

```sh
flutter pub get
dart format --output=none --set-exit-if-changed lib test tool/export_fixture_test.dart example/lib example/test example/integration_test
flutter analyze --fatal-infos
flutter test --coverage
python3 tool/check_coverage.py
python3 tool/check_privacy.py
python3 tool/check_vendor.py
```

Example and Android:

```sh
cd example
flutter test
flutter build apk --debug
cd android
./gradlew :workout_health_bridge:testDebugUnitTest
```

Run on a connected device:

```sh
cd example
flutter devices
flutter run -d DEVICE_ID
# Synthetic on-device integration test; no real health read:
flutter test integration_test/synthetic_test.dart -d DEVICE_ID
```

With full Xcode/CocoaPods available, run `flutter build ios --simulator --debug` from
`example`. Build success still needs a separate real-device HealthKit read verification.

The synthetic serialized output is [garmin-synthetic.json](garmin-synthetic.json).
Regenerate only synthetic data with `flutter test tool/export_fixture_test.dart` at the root.

## Device validation still required

1. On Android, deny all permissions, then grant only sessions; verify the session remains
   readable without unrelated permissions. Add distance/speed/heart rate incrementally.
2. Import the known Garmin run and compare duration, origin, distance and sample counts
   against Health Connect. Inspect logs for accidental payload disclosure.
3. Exercise multiple pages, missing/partial metrics, history permission and revoked access.
4. Test route absence, rejected consent, successful per-session consent and activity rotation.
5. Test changes pagination, metric updates, deletion and token expiry with a host-owned checkpoint.
6. Repeat relevant scenarios on iOS, including unknown read authorization and locked data.

No private application has been modified. See [host integration proposal](host-integration.md)
for the future boundary, and [release preparation](releasing.md) before any publication.
