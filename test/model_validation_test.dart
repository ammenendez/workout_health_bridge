import 'package:flutter_test/flutter_test.dart';
import 'package:workout_health_bridge/workout_health_bridge.dart';
import 'package:workout_health_bridge/src/models/value.dart';
import 'fixtures/fake_platform.dart';

void main() {
  test(
    'invalid source, coordinates, units and values are rejected in release too',
    () {
      expect(
        () => WorkoutSource(
          platform: HealthPlatform.healthConnect,
          application: '',
          applicationId: '',
        ),
        throwsArgumentError,
      );
      expect(
        () => RoutePoint(timestamp: start, latitude: 91, longitude: 0),
        throwsArgumentError,
      );
      expect(
        () => RoutePoint(
          timestamp: start,
          latitude: 0,
          longitude: double.infinity,
        ),
        throwsArgumentError,
      );
      expect(
        () => RoutePoint(
          timestamp: start,
          latitude: 0,
          longitude: 0,
          horizontalAccuracyMeters: -1,
        ),
        throwsArgumentError,
      );
      expect(
        () => RoutePoint(
          timestamp: start,
          latitude: 0,
          longitude: 0,
          altitudeMeters: double.nan,
        ),
        throwsArgumentError,
      );
      expect(
        () => MetricSample(
          timestamp: start,
          value: double.nan,
          unit: MetricUnit.bpm,
          source: source,
          recordId: 'id',
        ),
        throwsArgumentError,
      );
      expect(
        () => MetricSample(
          timestamp: start,
          value: -1,
          unit: MetricUnit.bpm,
          source: source,
          recordId: 'id',
        ),
        throwsArgumentError,
      );
      expect(
        () => MetricSample(
          timestamp: start,
          value: 1,
          unit: MetricUnit.bpm,
          source: source,
          recordId: '',
        ),
        throwsArgumentError,
      );
      expect(
        () => metric(WorkoutDataType.speed, MetricUnit.metersPerSecond, -1),
        throwsArgumentError,
      );
    },
  );
  test('optional aggregates validate units and bounds', () {
    final bpm = MetricSample(
      timestamp: start,
      value: 100,
      unit: MetricUnit.bpm,
      source: source,
      recordId: 'id',
    );
    expect(
      () => HeartRate(averageBpm: 180, maximumBpm: 100),
      throwsArgumentError,
    );
    expect(() => Elevation(totalGainMeters: -1), throwsArgumentError);
    expect(() => Elevation(samples: [bpm]), throwsArgumentError);
    expect(() => Cadence(samples: [bpm]), throwsArgumentError);
    expect(
      () => HeartRate(
        samples: [
          MetricSample(
            timestamp: start,
            value: 1,
            unit: MetricUnit.metersPerSecond,
            source: source,
            recordId: 'speed',
          ),
        ],
      ),
      throwsArgumentError,
    );
    expect(
      () => WorkoutLap(startedAt: end, endedAt: start, distanceMeters: 1),
      throwsArgumentError,
    );
  });
  test(
    'JSON rejects unsupported version, invalid dates and non-JSON metadata',
    () {
      final base = WorkoutNormalizer().normalize(session(), []).toJson();
      expect(
        () => RunningWorkout.fromJson({...base, 'schemaVersion': 2}),
        throwsFormatException,
      );
      expect(
        () => RunningWorkout.fromJson({...base, 'activityType': 'cycling'}),
        throwsFormatException,
      );
      expect(
        () => RunningWorkout.fromJson({
          ...base,
          'startedAt': '2026-09-05T09:24:00',
        }),
        throwsFormatException,
      );
      expect(
        () => RunningWorkout.fromJson({...base, 'durationSeconds': -1}),
        throwsArgumentError,
      );
      expect(
        () => RunningWorkout.fromJson({...base, 'durationSeconds': 1}),
        throwsArgumentError,
      );
      expect(
        () => RunningWorkout.fromJson({...base, 'activeDurationSeconds': 2000}),
        throwsArgumentError,
      );
      expect(
        () => RunningWorkout.fromJson({
          ...base,
          'distanceMeters': double.infinity,
        }),
        throwsArgumentError,
      );
      expect(
        () => RunningWorkout.fromJson({
          ...base,
          'metadata': {'unsupported': Object()},
        }),
        throwsArgumentError,
      );
      expect(
        () => RunningWorkout.fromJson({
          ...base,
          'endedAt': start.toIso8601String(),
        }),
        throwsArgumentError,
      );
      expect(() => HealthPlatform.fromWire('unknown'), throwsFormatException);
    },
  );
  test('all nested collections are defensively copied', () {
    final values = <String, Object?>{
      'nested': <String, Object?>{
        'list': [1, null, true, 'x'],
      },
    };
    final frozen = freezeJson(values)! as Map<String, Object?>;
    (values['nested']! as Map)['list'] = [9];
    expect((frozen['nested']! as Map)['list'], [1, null, true, 'x']);
    expect(() => (frozen['nested']! as Map)['new'] = 1, throwsUnsupportedError);
  });
  test('route result serialization and immutable points', () {
    final route = RouteResult(RouteStatus.available, [
      RoutePoint(timestamp: start, latitude: 0, longitude: 0),
    ]);
    expect(RouteResult.fromJson(route.toJson()), route);
    expect(() => route.points.clear(), throwsUnsupportedError);
  });
  test('nullable model summaries and missing lap distance round trip', () {
    final workout = RunningWorkout(
      externalId: 'optional',
      source: source,
      startedAt: start,
      endedAt: end,
      durationSeconds: 1800,
      laps: [WorkoutLap(startedAt: start, endedAt: end, distanceMeters: null)],
    );
    expect(RunningWorkout.fromJson(workout.toJson()), workout);
    expect(workout.source.toJson()['platform'], 'health_connect');
    expect(
      WorkoutSource.fromJson(
        WorkoutSource(
          platform: HealthPlatform.healthKit,
          application: 'Synthetic',
          applicationId: 'synthetic',
        ).toJson(),
      ).platform,
      HealthPlatform.healthKit,
    );
  });
}
