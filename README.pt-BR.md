# workout_health_bridge

[English](README.md) · [Instalação](docs/installation.md) · [Estado da entrega](docs/status.md)

Biblioteca Flutter/Dart para ler corridas do Health Connect e HealthKit e convertê-las
em um modelo normalizado. Não envia dados, não registra métricas em logs, não possui
telemetria, não agenda tarefas e não persiste treinos. O aplicativo hospedeiro controla
a autorização, a retenção e qualquer sincronização com servidores.

**A versão 0.1.0 é um protótipo local ainda não publicado.** A compilação Android e os
testes com dados simulados são verificáveis neste ambiente. A leitura real em aparelhos
e a compilação completa iOS ainda precisam ser validadas. A dependência `health`
corrigida está incluída localmente; sua distribuição deve ser resolvida antes de
publicar no pub.dev. Consulte [publicação](docs/releasing.md).

## Requisitos e instalação

- Validado com Flutter 3.41.7 e Dart 3.11.5; mínimo declarado 3.41 / 3.11.
- App Android API 26+; disponibilidade do Health Connect verificada separadamente.
- iOS 16+, Xcode completo, CocoaPods e capacidade HealthKit.

Coloque a biblioteca ao lado do aplicativo:

```yaml
dependencies:
  workout_health_bridge:
    path: ../workout_health_bridge
```

Configure o [AndroidManifest](docs/android.md) ou o [projeto iOS](docs/ios.md), execute
`flutter pub get` e solicite somente os tipos necessários à funcionalidade.

## Uso

```dart
import 'dart:convert';
import 'package:workout_health_bridge/workout_health_bridge.dart';

Future<String?> buscarCorridas() async {
  final bridge = WorkoutHealthBridge();
  if (!await bridge.isAvailable()) return null;
  final permissoes = await bridge.requestPermissions();
  if (permissoes.states[WorkoutDataType.session] == AccessState.denied) return null;
  // No iOS, unknown é esperado: o HealthKit não revela a negação de leitura.
  final fim = DateTime.now();
  final treinos = await bridge.getRunningWorkouts(
    start: fim.subtract(const Duration(days: 7)),
    end: fim,
    dataTypes: WorkoutHealthBridge.defaultDataTypes,
  );
  // O aplicativo recebe o JSON; a biblioteca não o imprime nem o envia.
  return jsonEncode(treinos.map((t) => t.toJson()).toList());
}
```

A API também oferece consulta por ID, diagnóstico, verificação de permissões,
solicitação explícita de rota, histórico e segundo plano, além de páginas de alterações
Android. As permissões padrão são sessão, distância, velocidade e frequência cardíaca,
sempre somente leitura. Os demais tipos são opcionais.

## Modelo e cálculos

`RunningWorkout` contém origem, ID externo, início/fim, duração decorrida e ativa
quando disponível, distância, velocidade/ritmo, frequência cardíaca, séries, elevação,
voltas, rota, calorias, passos, cadência e metadados da normalização.
Os modelos têm igualdade por valor, validação, JSON com `schemaVersion: 1` e coleções
imutáveis. Datas são UTC ISO 8601; unidades: metros, m/s, s/km, BPM, kcal e passos/minuto.

O cenário Garmin é sintético: 06:24–06:54 em UTC−03:00, 1.800 segundos, 5.370 metros,
10,74 km/h = 2,983333… m/s e 335,1955… s/km. Há amostras de velocidade e FC.
A [fixture](test/fixtures/fake_platform.dart) não contém dados de pessoas reais.

A distância registrada tem prioridade. Só estimamos distância com cobertura completa
da sessão e intervalos de até 30 segundos entre amostras. Parciais calculadas são
marcadas como estimadas e não são ajustadas artificialmente à distância oficial.
Dados de outras origens não são somados. Ausência de dado permanece opcional.

## Executar e testar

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
flutter run -d ID_DO_DISPOSITIVO
```

No exemplo, use **Usar corrida simulada** ou autorize a leitura no aparelho. O texto de
privacidade fica sempre visível. A visualização do JSON é local e depende de um clique.

O CI exige formatação, análise, testes, cobertura mínima de 90% das linhas Dart da
biblioteca, verificações de privacidade e builds Android/iOS. A cobertura nativa e a
validação em dispositivos são separadas: testes simulados não comprovam integração real.

## Guias

- [Instalação](docs/installation.md) e [permissões](docs/permissions.md)
- [Android](docs/android.md) e [iOS](docs/ios.md)
- [Sincronização incremental e segundo plano](docs/background-sync.md)
- [Arquitetura e cálculos](docs/architecture.md)
- [Privacidade e política de não coleta](docs/privacy.md)
- [Proposta de integração no aplicativo hospedeiro](docs/host-integration.md)
- [Limitações](docs/status.md) e [preparação da publicação](docs/releasing.md)
- [Contribuição](CONTRIBUTING.md) e [conduta](CODE_OF_CONDUCT.md)

Licença MIT. O `health` mantém licença e atribuição originais da DTU;
consulte [dependências](third_party/NOTICE.md). Não há integração com Strava.

[Complete file inventory / Inventário completo de arquivos](docs/files.md).
