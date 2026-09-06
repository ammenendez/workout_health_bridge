import 'dart:convert';
import 'package:flutter_test/flutter_test.dart';
import 'package:workout_health_bridge/workout_health_bridge.dart';
import 'fixtures/fake_platform.dart';

void main() {
  final normalizer = WorkoutNormalizer();
  test('Garmin: 30 minutes, 5370m, 10.74km/h, samples and heart rate', () {
    final workout = normalizer.normalize(session(), [
      ...speedRecords(),
      metric(WorkoutDataType.heartRate, MetricUnit.bpm, 148, to: start),
    ]);
    expect(workout.durationSeconds, 1800);
    expect(workout.distanceMeters, 5370);
    expect(workout.averageSpeedMetersPerSecond, closeTo(2.98333333, 1e-7));
    expect(workout.averagePaceSecondsPerKm, closeTo(335.1955307, 1e-6));
    expect(workout.speedSamples, hasLength(181));
    expect(workout.heartRate!.averageBpm, 148);
    expect(workout.heartRate!.maximumBpm, 148);
    expect(workout.laps, hasLength(6));
    expect(workout.laps.last.distanceMeters, closeTo(370, 1e-6));
    expect(workout.laps.last.endedAt, end);
    expect(workout.metadata['distanceEstimated'], false);
  });
  test('missing distance uses complete speed series', () {
    final workout = normalizer.normalize(
      session(distance: null),
      speedRecords(),
    );
    expect(workout.distanceMeters, closeTo(5370, 1e-6));
    expect(workout.metadata['distanceEstimated'], true);
  });
  test('missing or sparse speed never fabricates distance', () {
    for (final samples in [
      <MetricRecord>[],
      speedRecords(interval: 120),
      speedRecords().skip(1).toList(),
    ]) {
      final workout = normalizer.normalize(session(distance: null), samples);
      expect(workout.distanceMeters, isNull);
      expect(workout.averagePaceSecondsPerKm, isNull);
      expect(workout.laps, isEmpty);
    }
  });
  test('official distance takes precedence over speed integration', () {
    expect(
      normalizer
          .normalize(session(distance: 5000), speedRecords())
          .distanceMeters,
      5000,
    );
  });
  test('missing HR, route and incomplete metrics remain optional', () {
    final workout = normalizer.normalize(session(distance: null), []);
    expect(workout.heartRate!.samples, isEmpty);
    expect(workout.heartRate!.averageBpm, isNull);
    expect(workout.route, isEmpty);
    expect(workout.routeStatus, RouteStatus.notRequested);
    expect(workout.steps, isNull);
    expect(workout.calories, isNull);
  });
  test('exclude out-of-window and other-source data', () {
    final alien = WorkoutSource(
      platform: HealthPlatform.healthConnect,
      application: 'Other',
      applicationId: 'synthetic.other',
    );
    final workout = normalizer.normalize(session(), [
      metric(
        WorkoutDataType.heartRate,
        MetricUnit.bpm,
        999,
        from: start.subtract(const Duration(seconds: 1)),
        to: start,
      ),
      metric(
        WorkoutDataType.heartRate,
        MetricUnit.bpm,
        999,
        from: end,
        to: end.add(const Duration(seconds: 1)),
      ),
      metric(WorkoutDataType.heartRate, MetricUnit.bpm, 999, origin: alien),
      metric(WorkoutDataType.heartRate, MetricUnit.bpm, 140, id: 'valid'),
    ]);
    expect(workout.heartRate!.samples, hasLength(1));
    expect(workout.heartRate!.averageBpm, 140);
  });
  test('duplicates preserve distinct samples of the same record series', () {
    final records = speedRecords();
    final workout = normalizer.normalize(session(), [...records, ...records]);
    expect(workout.speedSamples, hasLength(181));
  });
  test('sum recorded units, optional metrics and cadence', () {
    final workout = normalizer.normalize(session(distance: null), [
      metric(WorkoutDataType.distance, MetricUnit.kilometers, 5.37),
      metric(WorkoutDataType.calories, MetricUnit.calories, 300000),
      metric(WorkoutDataType.steps, MetricUnit.count, 5300),
      metric(WorkoutDataType.cadence, MetricUnit.stepsPerMinute, 170),
      metric(WorkoutDataType.elevation, MetricUnit.metersElevation, -5),
      metric(WorkoutDataType.elevationGain, MetricUnit.meters, 45),
    ]);
    expect(workout.distanceMeters, 5370);
    expect(workout.calories, 300);
    expect(workout.steps, 5300);
    expect(workout.cadence!.averageStepsPerMinute, 170);
    expect(workout.elevation!.samples.single.value, -5);
    expect(workout.elevation!.totalGainMeters, 45);
  });
  test('overlapping and partial cumulative records are not totals', () {
    final records = [
      metric(WorkoutDataType.distance, MetricUnit.meters, 500),
      metric(WorkoutDataType.distance, MetricUnit.meters, 500, id: 'overlap'),
    ];
    expect(
      normalizer.normalize(session(distance: null), records).distanceMeters,
      isNull,
    );
    expect(
      normalizer.normalize(session(distance: null), [
        metric(
          WorkoutDataType.distance,
          MetricUnit.meters,
          500,
          to: start.add(const Duration(minutes: 5)),
        ),
      ]).distanceMeters,
      isNull,
    );
  });
  test('unsupported units are diagnosed without coercion', () {
    final workout = normalizer.normalize(session(distance: null), [
      metric(WorkoutDataType.distance, MetricUnit.bpm, 20),
      metric(WorkoutDataType.speed, MetricUnit.count, 20),
    ]);
    expect(workout.distanceMeters, isNull);
    expect(workout.speedSamples, isEmpty);
    expect(workout.metadata['warnings'], hasLength(2));
  });
  test('conversion and zero-speed pace', () {
    expect(
      WorkoutCalculations.metersPerSecond(10.74),
      closeTo(2.983333333, 1e-8),
    );
    expect(WorkoutCalculations.pace(4), 250);
    expect(WorkoutCalculations.pace(0), isNull);
    expect(() => WorkoutCalculations.metersPerSecond(-1), throwsArgumentError);
    expect(
      () => WorkoutCalculations.metersPerSecond(double.nan),
      throwsArgumentError,
    );
  });
  test('JSON round trip, equality, hash and immutable collections', () {
    final workout = normalizer.normalize(session(), speedRecords());
    final copy = RunningWorkout.fromJson(
      Map<String, Object?>.from(
        jsonDecode(jsonEncode(workout.toJson())) as Map,
      ),
    );
    expect(copy, workout);
    expect(copy.hashCode, workout.hashCode);
    expect(() => workout.speedSamples.clear(), throwsUnsupportedError);
    expect(() => workout.metadata.clear(), throwsUnsupportedError);
    expect(
      () => (workout.metadata['warnings']! as List).add('x'),
      throwsUnsupportedError,
    );
    expect(workout.toString(), isNot(contains('5370')));
    expect(copy.startedAt.isUtc, true);
  });
  test('route consent, valid route and clipping', () {
    final route = [
      RoutePoint(
        timestamp: start,
        latitude: -9,
        longitude: -35,
        altitudeMeters: 8,
      ),
      RoutePoint(
        timestamp: end.add(const Duration(seconds: 1)),
        latitude: -9,
        longitude: -35,
      ),
    ];
    final workout = normalizer.normalize(
      session(),
      [],
      route: RouteResult(RouteStatus.available, route),
    );
    expect(workout.route, hasLength(1));
    expect(RunningWorkout.fromJson(workout.toJson()), workout);
    expect(
      normalizer
          .normalize(
            session(),
            [],
            route: RouteResult(RouteStatus.consentRequired),
          )
          .routeStatus,
      RouteStatus.consentRequired,
    );
  });
  test('preserves recorded laps and active duration', () {
    final raw = RawWorkout(
      id: 'lap-test',
      source: source,
      start: start,
      end: end,
      activeDurationSeconds: 1700,
      laps: [WorkoutLap(startedAt: start, endedAt: end, distanceMeters: 5370)],
    );
    final workout = normalizer.normalize(raw, []);
    expect(workout.laps.single.estimated, false);
    expect(workout.activeDurationSeconds, 1700);
  });
  test('accelerating speed split solves curve rather than averaging times', () {
    final a = start;
    final b = start.add(const Duration(seconds: 30));
    final points = [
      MetricSample(
        timestamp: a,
        value: 0,
        unit: MetricUnit.metersPerSecond,
        source: source,
        recordId: 'a',
      ),
      MetricSample(
        timestamp: b,
        value: 100,
        unit: MetricUnit.metersPerSecond,
        source: source,
        recordId: 'b',
      ),
    ];
    final splits = WorkoutCalculations.kilometerSplits(points, a, b);
    expect(
      splits.first.endedAt.difference(a).inMilliseconds,
      closeTo(24495, 2),
    );
    expect(splits.last.distanceMeters, closeTo(500, 1e-8));
  });
}
