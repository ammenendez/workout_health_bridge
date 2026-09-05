import '../models/workout.dart';

class WorkoutCalculations {
  static double metersPerSecond(double kmh) {
    if (!kmh.isFinite || kmh < 0) throw ArgumentError('Invalid speed');
    return kmh / 3.6;
  }

  static double? pace(double? speed) =>
      speed != null && speed > 0 ? 1000 / speed : null;

  /// Trapezoidal integration only for complete, bounded sampling coverage.
  /// Never extrapolates across gaps or outside the workout.
  static double? estimateDistance(
    List<MetricSample> samples,
    DateTime start,
    DateTime end, {
    Duration maximumGap = const Duration(seconds: 30),
  }) {
    if (samples.length < 2 ||
        samples.first.timestamp != start ||
        samples.last.timestamp != end) {
      return null;
    }
    var distance = 0.0;
    for (var i = 1; i < samples.length; i++) {
      final dt = samples[i].timestamp.difference(samples[i - 1].timestamp);
      if (dt <= Duration.zero || dt > maximumGap) return null;
      distance +=
          (samples[i - 1].value + samples[i].value) /
          2 *
          dt.inMicroseconds /
          1e6;
    }
    return distance;
  }

  /// Splits use the same piecewise-linear speed curve as distance estimation.
  /// A final partial kilometer is included. No scaling to an official total.
  static List<WorkoutLap> kilometerSplits(
    List<MetricSample> samples,
    DateTime start,
    DateTime end,
  ) {
    final total = estimateDistance(samples, start, end);
    if (total == null || total <= 0) return [];
    final laps = <WorkoutLap>[];
    var cumulative = 0.0;
    var target = 1000.0;
    var lapStart = start;
    for (var i = 1; i < samples.length; i++) {
      final a = samples[i - 1];
      final b = samples[i];
      final seconds = b.timestamp.difference(a.timestamp).inMicroseconds / 1e6;
      final area = (a.value + b.value) / 2 * seconds;
      while (target <= cumulative + area + 1e-8) {
        final needed = target - cumulative;
        var lo = 0.0;
        var hi = seconds;
        // Monotone integral; bisection also handles deceleration and zero speed.
        for (var n = 0; n < 50; n++) {
          final t = (lo + hi) / 2;
          final d = a.value * t + (b.value - a.value) * t * t / (2 * seconds);
          if (d < needed) {
            lo = t;
          } else {
            hi = t;
          }
        }
        final at = a.timestamp.add(
          Duration(microseconds: (((lo + hi) / 2) * 1e6).round()),
        );
        if (at.isAfter(lapStart)) {
          laps.add(
            WorkoutLap(
              startedAt: lapStart,
              endedAt: at,
              distanceMeters: 1000,
              estimated: true,
            ),
          );
          lapStart = at;
        }
        target += 1000;
      }
      cumulative += area;
    }
    final remainder = total - (target - 1000);
    if (remainder > 1e-6 && end.isAfter(lapStart)) {
      laps.add(
        WorkoutLap(
          startedAt: lapStart,
          endedAt: end,
          distanceMeters: remainder,
          estimated: true,
        ),
      );
    }
    return laps;
  }
}
