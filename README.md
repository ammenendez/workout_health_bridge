# workout_health_bridge

[Português](README.pt-BR.md) · [Installation](docs/installation.md) · [Status](docs/status.md)

Read running workouts from Android Health Connect and Apple HealthKit into a typed,
normalized Dart model. The library does not send data, log health payloads, install
telemetry, schedule tasks or persist workouts. The host application controls consent,
retention and any server synchronization.

**0.1.0 is an unreleased local prototype.** Android APK compilation and synthetic tests
are supported. Real-device health reads and full iOS compilation still need verification.
The bundled, patched `health` dependency currently prevents direct pub.dev publication.
See [release preparation](docs/releasing.md); there is no published package or remote
repository claimed by this checkout.

## Requirements and installation

- Flutter 3.41.7 / Dart 3.11.5 tested; declared minimum Flutter 3.41 / Dart 3.11.
- Android API 26+ to install the app; Health Connect availability must be checked
  separately. Android 14+ integrates the provider; earlier supported versions need it installed.
- iOS 16+, full Xcode, CocoaPods and HealthKit capability.

Place this repository next to your app and add:

```yaml
dependencies:
  workout_health_bridge:
    path: ../workout_health_bridge
```

Configure the [Android manifest](docs/android.md) or [iOS project](docs/ios.md), then run
`flutter pub get`. Request only the types your feature needs.

## Usage

```dart
import 'dart:convert';
import 'package:workout_health_bridge/workout_health_bridge.dart';

Future<String?> readRunningWorkouts() async {
  final bridge = WorkoutHealthBridge();
  if (!await bridge.isAvailable()) return null;
  final permission = await bridge.requestPermissions();
  // On iOS, read authorization is intentionally unknown; do not treat it as denied.
  if (permission.states[WorkoutDataType.session] == AccessState.denied) return null;
  final end = DateTime.now();
  final workouts = await bridge.getRunningWorkouts(
    start: end.subtract(const Duration(days: 7)),
    end: end,
    dataTypes: WorkoutHealthBridge.defaultDataTypes,
  );
  // Return to the host. Do not print or automatically upload health JSON.
  return jsonEncode(workouts.map((w) => w.toJson()).toList());
}
```

Other methods: `checkPermissions`, `getWorkoutById`, `diagnostics`,
`requestWorkoutRoute`, `requestHistoryPermission`, `requestBackgroundPermission`,
`createChangesToken` and `getChanges`. See [API semantics](docs/architecture.md).
Routes, calories, steps, cadence and elevation gain are opt-in. Default permissions
are sessions and distance, all read-only by default. The bridge can still model speed and other metrics when an integrator explicitly opts into them.

## Normalized data

`RunningWorkout` includes source, platform-scoped ID, start/end, elapsed and optional
active duration, distance, average speed/pace, heart-rate summary and samples, speed
samples, elevation, laps, route, calories, steps, cadence and safe derivation metadata.
Models support value equality and JSON serialization with `schemaVersion: 1`.
Collections are immutable. Dates use UTC ISO 8601; distance uses meters, speed m/s,
pace s/km, heart rate BPM, calories kcal and cadence steps/minute.

Synthetic Garmin fixture: 06:24–06:54 at UTC−03:00, 1,800 seconds, 5,370 meters,
10.74 km/h = 2.983333… m/s, 335.1955… s/km. See
[test fixtures](test/fixtures/fake_platform.dart) and the example's synthetic mode.

Missing distance is estimated only with complete speed coverage and no gap greater
than 30 seconds. Recorded distance takes priority. Kilometer splits are marked
estimated and are not scaled to an official total. No cross-source metrics are merged.
Missing data is not zero. See [limitations](docs/status.md).

## Run and test

```sh
flutter pub get
flutter analyze --fatal-infos
flutter test --coverage
python3 tool/check_coverage.py
python3 tool/check_privacy.py
python3 tool/check_vendor.py
cd example
flutter test
flutter devices
flutter run -d DEVICE_ID
```

In the demo, select **Usar corrida simulada** for synthetic data, or explicitly authorize
and read real health data. The app always displays its privacy explanation. It does not
request background, history, route, step or calorie permissions by default.

CI enforces formatting, analysis, at least 90% Dart library line coverage, privacy
checks, example tests and Android/iOS builds. Native/device coverage is separate;
a passing simulated test does not establish Garmin or HealthKit interoperability.

## Documentation

- [Installation](docs/installation.md), [permissions](docs/permissions.md)
- [Android](docs/android.md), [iOS](docs/ios.md)
- [Background and incremental synchronization](docs/background-sync.md)
- [Architecture and calculations](docs/architecture.md)
- [Privacy and explicit non-collection policy](docs/privacy.md)
- [Host integration proposal](docs/host-integration.md)
- [Limitations and acceptance status](docs/status.md), [release preparation](docs/releasing.md)
- [Contributing](CONTRIBUTING.md), [code of conduct](CODE_OF_CONDUCT.md)

MIT licensed. Bundled `health` retains its original DTU MIT attribution;
see [third-party notice](third_party/NOTICE.md). No Strava integration is used.

[Complete file inventory / Inventário completo de arquivos](docs/files.md).
