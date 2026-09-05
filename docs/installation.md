# Installation / Instalação

Use Flutter 3.41.7 and Dart 3.11.5 to reproduce the current build. Clone/copy the whole
repository, including `third_party/health`; do not copy only `lib`. Until the audited
fork has a distributable release, use a local checkout and `path` dependency.

Use o repositório inteiro, incluindo a dependência corrigida. Para reproduzir o ambiente,
use Flutter 3.41.7 e Dart 3.11.5. A distribuição por Git/pub.dev ainda depende da estratégia
de distribuição do fork; veja [releasing.md](releasing.md).

```yaml
dependencies:
  workout_health_bridge:
    path: ../workout_health_bridge
```

```sh
flutter pub get
flutter analyze --fatal-infos
flutter test --coverage
python3 tool/check_coverage.py
```

Configure Android/iOS before running. Health Connect does not work on desktop or web.
An unavailable platform returns false; a failed platform query throws a safe typed error.
The example's synthetic mode does not need health authorization, but the included native
app must still be built on a supported target.

Configure Android/iOS antes de executar. Desktop e web não oferecem leitura de saúde.
O modo simulado do exemplo não solicita autorização nem usa informações reais.
