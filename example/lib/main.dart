import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:workout_health_bridge/workout_health_bridge.dart';

void main() => runApp(const WorkoutDemo());

class WorkoutDemo extends StatelessWidget {
  const WorkoutDemo({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Workout Health Bridge',
    theme: ThemeData(colorSchemeSeed: Colors.teal, useMaterial3: true),
    home: const DemoScreen(),
  );
}

class DemoScreen extends StatefulWidget {
  const DemoScreen({super.key});
  @override
  State<DemoScreen> createState() => _DemoScreenState();
}

class _DemoScreenState extends State<DemoScreen> {
  final bridge = WorkoutHealthBridge();
  String status = 'Escolha dados simulados ou autorize a leitura no aparelho.';
  String? routeStatus;
  bool busy = false;
  List<RunningWorkout> workouts = [];
  DateTimeRange period = DateTimeRange(
    start: DateTime.now().subtract(const Duration(days: 7)),
    end: DateTime.now(),
  );
  Future<void> run(Future<void> Function() operation) async {
    setState(() => busy = true);
    try {
      await operation();
    } catch (error) {
      if (mounted) {
        setState(
          () => status = error is WorkoutBridgeException
              ? 'Falha: ${error.code}'
              : 'Não foi possível concluir a operação.',
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Workout Health Bridge')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        const Text(
          'Privacidade',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        const Text(
          'Esta demonstração lê treinos apenas com sua autorização. Não envia dados, não salva histórico e não registra métricas no console. Você pode revogar o acesso nos ajustes de saúde do aparelho.',
        ),
        const SizedBox(height: 16),
        Text(status),
        if (busy) const LinearProgressIndicator(),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            FilledButton(
              onPressed: busy
                  ? null
                  : () => setState(() {
                      workouts = [syntheticWorkout()];
                      status = 'Corrida Garmin simulada — nenhum dado pessoal.';
                    }),
              child: const Text('Usar corrida simulada'),
            ),
            OutlinedButton(
              onPressed: busy
                  ? null
                  : () => run(() async {
                      final available = await bridge.isAvailable();
                      if (mounted) {
                        setState(
                          () => status = available
                              ? 'Plataforma disponível.'
                              : 'Health Connect/HealthKit indisponível neste dispositivo.',
                        );
                      }
                    }),
              child: const Text('Verificar disponibilidade'),
            ),
            OutlinedButton(
              onPressed: busy
                  ? null
                  : () => run(() async {
                      final report = await bridge.requestPermissions();
                      if (mounted) {
                        setState(
                          () => status =
                              'Permissões: ${report.states.entries.map((e) => '${e.key.name}: ${e.value.name}').join(', ')}. No iOS, unknown é esperado.',
                        );
                      }
                    }),
              child: const Text('Autorizar leitura'),
            ),
            OutlinedButton(
              onPressed: busy
                  ? null
                  : () => run(() async {
                      final selected = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2000),
                        lastDate: DateTime.now(),
                        initialDateRange: period,
                      );
                      if (selected != null && mounted) {
                        setState(
                          () => period = DateTimeRange(
                            start: selected.start,
                            end: selected.end.add(const Duration(days: 1)),
                          ),
                        );
                      }
                    }),
              child: const Text('Escolher período'),
            ),
            OutlinedButton(
              onPressed: busy
                  ? null
                  : () => run(() async {
                      final result = await bridge.getRunningWorkouts(
                        start: period.start,
                        end: period.end,
                        dataTypes: WorkoutHealthBridge.defaultDataTypes,
                      );
                      if (mounted) {
                        setState(() {
                          workouts = result;
                          routeStatus = null;
                          status =
                              '${result.length} corrida(s). Ausência de resultados também pode indicar acesso limitado.';
                        });
                      }
                    }),
              child: const Text('Buscar corridas'),
            ),
          ],
        ),
        for (final workout in workouts)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    workout.source.application,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    '${workout.startedAt.toLocal()} • ${workout.durationSeconds / 60} min',
                  ),
                  Text(
                    'Distância: ${workout.distanceMeters?.toStringAsFixed(1) ?? 'indisponível'} m',
                  ),
                  Text(
                    'Velocidade: ${workout.averageSpeedMetersPerSecond?.toStringAsFixed(3) ?? 'indisponível'} m/s',
                  ),
                  Text(
                    'Amostras: ${workout.speedSamples.length} velocidade; ${workout.heartRate?.samples.length ?? 0} FC',
                  ),
                  if (workout.laps.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    const Text(
                      'Pace por km',
                      style: TextStyle(fontWeight: FontWeight.bold),
                    ),
                    for (var i = 0; i < workout.laps.length; i++)
                      Text(
                        '${i + 1}. ${_formatLapDistance(workout.laps[i].distanceMeters)} — ${_formatPace(workout.laps[i].paceSecondsPerKm)}',
                      ),
                  ],
                  OutlinedButton.icon(
                    onPressed: busy
                        ? null
                        : () => run(() async {
                            final route = await bridge.requestWorkoutRoute(
                              workout.externalId,
                            );
                            if (!mounted) return;
                            setState(() {
                              routeStatus = switch (route.status) {
                                RouteStatus.available =>
                                  'Rota disponível: ${route.points.length} pontos GPS.',
                                RouteStatus.consentRequired =>
                                  'O Health Connect exige consentimento específico; a existência da rota ainda não foi confirmada.',
                                RouteStatus.consentDenied =>
                                  'O consentimento da rota não foi concluído; a existência da rota ainda não foi confirmada.',
                                RouteStatus.noData =>
                                  'Nenhuma rota GPS foi encontrada para esta corrida.',
                                RouteStatus.unavailable =>
                                  'A leitura da rota não está disponível neste aparelho.',
                                RouteStatus.notRequested =>
                                  'A rota ainda não foi consultada.',
                              };
                            });
                          }),
                    icon: const Icon(Icons.route),
                    label: const Text('Verificar rota GPS'),
                  ),
                  TextButton(
                    onPressed: () => showDialog<void>(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('JSON local'),
                        content: SingleChildScrollView(
                          child: SelectableText(
                            const JsonEncoder.withIndent(
                              '  ',
                            ).convert(workout.toJson()),
                          ),
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('Fechar'),
                          ),
                        ],
                      ),
                    ),
                    child: const Text('Ver JSON'),
                  ),
                ],
              ),
            ),
          ),
        if (routeStatus != null)
          Card(
            color: Theme.of(context).colorScheme.secondaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Text(routeStatus!),
            ),
          ),
      ],
    ),
  );
}

String _formatLapDistance(double? meters) => meters == null
    ? 'distância indisponível'
    : '${(meters / 1000).toStringAsFixed(2)} km';

String _formatPace(double? secondsPerKm) {
  if (secondsPerKm == null || !secondsPerKm.isFinite) {
    return 'pace indisponível';
  }
  final totalSeconds = secondsPerKm.round();
  return '${totalSeconds ~/ 60}:${(totalSeconds % 60).toString().padLeft(2, '0')} min/km';
}

RunningWorkout syntheticWorkout() {
  final start = DateTime.parse('2026-09-05T06:24:00-03:00');
  final end = start.add(const Duration(minutes: 30));
  final source = WorkoutSource(
    platform: HealthPlatform.healthConnect,
    application: 'Garmin Connect (simulado)',
    applicationId: 'synthetic.garmin',
  );
  return WorkoutNormalizer().normalize(
    RawWorkout(
      id: 'synthetic-running-001',
      source: source,
      start: start,
      end: end,
      distanceMeters: 5370,
    ),
    [
      for (var seconds = 0; seconds <= 1800; seconds += 10)
        MetricRecord(
          id: 'speed-$seconds',
          type: WorkoutDataType.speed,
          unit: MetricUnit.kilometersPerHour,
          value: 10.74,
          start: start.add(Duration(seconds: seconds)),
          end: start.add(Duration(seconds: seconds)),
          source: source,
        ),
      for (var seconds = 0; seconds <= 1800; seconds += 30)
        MetricRecord(
          id: 'hr-$seconds',
          type: WorkoutDataType.heartRate,
          unit: MetricUnit.bpm,
          value: 145,
          start: start.add(Duration(seconds: seconds)),
          end: start.add(Duration(seconds: seconds)),
          source: source,
        ),
    ],
  );
}
