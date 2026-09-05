# Contributing / Como contribuir

Contributions are welcome. Discuss API changes in an issue before implementation.
Use only synthetic health data in issues, tests, screenshots and fixtures. Never attach
real workout JSON, locations, health exports, credentials or private application code.

Contribuições são bem-vindas. Discuta alterações de contrato antes de implementá-las.
Use somente dados sintéticos. Não publique dados reais de saúde ou credenciais.

## Architecture / Arquitetura

Keep models, normalization and calculations independent of Flutter and native SDKs.
Put platform details behind WorkoutPlatform. Preserve unknown/missing data as optional;
never replace absence with zero. Request read permissions only. Do not add network,
logging, telemetry or persistence without an explicit public API design discussion.

## Validation / Validação

```sh
flutter pub get
dart format lib test example/lib example/test example/integration_test
flutter analyze --fatal-infos
flutter test --coverage
python3 tool/check_coverage.py
python3 tool/check_privacy.py
python3 tool/check_vendor.py
cd example
flutter test
flutter build apk --debug
```

Dart library line coverage must remain at least 90%; device/native behavior needs
separate tests. Include regression cases, documentation and CHANGELOG updates.
For changes to the bundled dependency, update its complete upstream patch and hash
manifest after review; do not silently edit or replace it. Retain upstream attribution.
See docs/releasing.md. CI does not publish releases automatically.
