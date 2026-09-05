// Maintainer-only export of synthetic data; never reads the health platform.
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:workout_health_bridge/workout_health_bridge.dart';
import '../test/fixtures/fake_platform.dart';

void main() {
  test('export synthetic Garmin example JSON', () {
    final workout = WorkoutNormalizer().normalize(session(), [
      ...speedRecords(),
      for (var seconds = 0; seconds <= 1800; seconds += 30)
        metric(
          WorkoutDataType.heartRate,
          MetricUnit.bpm,
          145,
          from: start.add(Duration(seconds: seconds)),
          to: start.add(Duration(seconds: seconds)),
          id: 'hr-$seconds',
        ),
    ]);
    File('docs/garmin-synthetic.json').writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert(workout.toJson())}\n',
    );
  });
}
