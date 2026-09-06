import '../calculations/workout_calculations.dart';
import '../deduplication/deduplicator.dart';
import '../models/workout.dart';
import '../platform/workout_platform.dart';

class WorkoutNormalizer {
  RunningWorkout normalize(
    RawWorkout workout,
    List<MetricRecord> records, {
    RouteResult? route,
    List<String> warnings = const [],
  }) {
    final accepted = WorkoutDeduplicator.records(
      records.where(
        (r) =>
            r.source.platform == workout.source.platform &&
            r.source.applicationId == workout.source.applicationId &&
            !r.start.isBefore(workout.start) &&
            !r.end.isAfter(workout.end),
      ),
    );
    final issues = <String>[...warnings];
    List<MetricSample> samples(WorkoutDataType type, MetricUnit target) {
      final byTime = <DateTime, MetricSample>{};
      for (final r in accepted.where((r) => r.type == type)) {
        final value = convert(r.value, r.unit, target);
        if (value == null) {
          issues.add('unsupportedUnit:${type.name}');
          continue;
        }
        // Same timestamp with different records is ambiguous; do not double weight.
        byTime.putIfAbsent(
          r.start.toUtc(),
          () => MetricSample(
            timestamp: r.start,
            value: value,
            unit: target,
            source: r.source,
            recordId: r.id,
          ),
        );
      }
      return byTime.values.toList()
        ..sort((a, b) => a.timestamp.compareTo(b.timestamp));
    }

    double? sum(WorkoutDataType type, MetricUnit target) {
      final selected = accepted.where((r) => r.type == type).toList()
        ..sort((a, b) => a.start.compareTo(b.start));
      if (selected.isEmpty) return null;
      double total = 0;
      DateTime? previousEnd;
      for (final r in selected) {
        if (previousEnd != null && r.start.isBefore(previousEnd)) {
          issues.add('overlappingMetric:${type.name}');
          return null;
        }
        final value = convert(r.value, r.unit, target);
        if (value == null) {
          issues.add('unsupportedUnit:${type.name}');
          return null;
        }
        total += value;
        previousEnd = r.end;
      }
      // A partial cumulative series is not an official workout total.
      if (selected.first.start != workout.start ||
          selected.last.end != workout.end ||
          Iterable<int>.generate(
            selected.length - 1,
          ).any((i) => selected[i].end != selected[i + 1].start)) {
        issues.add('incompleteCoverage:${type.name}');
        return null;
      }
      return total;
    }

    final speed = samples(WorkoutDataType.speed, MetricUnit.metersPerSecond);
    final hr = samples(WorkoutDataType.heartRate, MetricUnit.bpm);
    final altitude = samples(
      WorkoutDataType.elevation,
      MetricUnit.metersElevation,
    );
    if (altitude.isEmpty && route != null) {
      altitude.addAll(
        route.points
            .where(
              (p) =>
                  p.altitudeMeters != null &&
                  !p.timestamp.isBefore(workout.start) &&
                  !p.timestamp.isAfter(workout.end),
            )
            .map(
              (p) => MetricSample(
                timestamp: p.timestamp,
                value: p.altitudeMeters!,
                unit: MetricUnit.metersElevation,
                source: workout.source,
                recordId: workout.id,
              ),
            ),
      );
      altitude.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    }
    final cadence = samples(WorkoutDataType.cadence, MetricUnit.stepsPerMinute);
    final recordedDistance =
        workout.distanceMeters ??
        sum(WorkoutDataType.distance, MetricUnit.meters);
    final estimated = recordedDistance == null
        ? WorkoutCalculations.estimateDistance(
            speed,
            workout.start,
            workout.end,
          )
        : null;
    final distance = recordedDistance ?? estimated;
    final seconds = workout.end.difference(workout.start).inMicroseconds / 1e6;
    final averageSpeed = distance != null && seconds > 0
        ? distance / seconds
        : null;
    double? mean(List<MetricSample> values) => values.isEmpty
        ? null
        : values.fold(0.0, (a, s) => a + s.value) / values.length;
    double? max(List<MetricSample> values) => values.isEmpty
        ? null
        : values.map((e) => e.value).reduce((a, b) => a > b ? a : b);
    final filteredRoute =
        route?.points
            .where(
              (p) =>
                  !p.timestamp.isBefore(workout.start) &&
                  !p.timestamp.isAfter(workout.end),
            )
            .toList() ??
        <RoutePoint>[];
    return RunningWorkout(
      externalId: workout.id,
      source: workout.source,
      startedAt: workout.start,
      endedAt: workout.end,
      durationSeconds: seconds,
      activeDurationSeconds: workout.activeDurationSeconds,
      distanceMeters: distance,
      averageSpeedMetersPerSecond: averageSpeed,
      averagePaceSecondsPerKm: WorkoutCalculations.pace(averageSpeed),
      heartRate: HeartRate(
        averageBpm: mean(hr),
        maximumBpm: max(hr),
        samples: hr,
      ),
      speedSamples: speed,
      elevation: Elevation(
        totalGainMeters:
            workout.elevationGainMeters ??
            sum(WorkoutDataType.elevationGain, MetricUnit.meters),
        samples: altitude,
      ),
      laps: workout.laps.isNotEmpty
          ? workout.laps
          : (recordedDistance == null && estimated == null)
          ? const []
          : WorkoutCalculations.kilometerSplits(
              speed,
              workout.start,
              workout.end,
              officialDistanceMeters: recordedDistance ?? estimated,
            ),
      route: filteredRoute,
      routeStatus: route?.status ?? RouteStatus.notRequested,
      calories:
          workout.calories ??
          sum(WorkoutDataType.calories, MetricUnit.kilocalories),
      steps:
          workout.steps ??
          sum(WorkoutDataType.steps, MetricUnit.count)?.round(),
      cadence: Cadence(averageStepsPerMinute: mean(cadence), samples: cadence),
      metadata: {
        'distanceEstimated': estimated != null,
        'distanceMethod': recordedDistance != null
            ? 'recorded'
            : estimated != null
            ? 'speedTrapezoidal'
            : 'unavailable',
        'averageSpeedBasis': 'elapsedDuration',
        'heartRateAverageMethod': 'sampleMean',
        'warnings': issues.toSet().toList(),
      },
    );
  }

  static double? convert(double value, MetricUnit from, MetricUnit to) {
    if (from == to) return value;
    if (from == MetricUnit.kilometersPerHour &&
        to == MetricUnit.metersPerSecond) {
      return WorkoutCalculations.metersPerSecond(value);
    }
    if (from == MetricUnit.kilometers && to == MetricUnit.meters) {
      return value * 1000;
    }
    if (from == MetricUnit.calories && to == MetricUnit.kilocalories) {
      return value / 1000;
    }
    return null;
  }
}
