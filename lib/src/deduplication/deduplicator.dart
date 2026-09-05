import '../models/workout.dart';
import '../platform/workout_platform.dart';

class WorkoutDeduplicator {
  static List<RunningWorkout> workouts(Iterable<RunningWorkout> workouts) => {
    for (final w in workouts)
      (w.source.platform, w.source.applicationId, w.externalId): w,
  }.values.toList();
  static List<MetricRecord> records(Iterable<MetricRecord> records) => {
    // A series record can share an ID across many distinct samples.
    for (final r in records)
      (r.source.platform, r.source.applicationId, r.id, r.type, r.start, r.end):
          r,
  }.values.toList();
}
