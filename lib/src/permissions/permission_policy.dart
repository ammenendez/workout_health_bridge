import '../platform/workout_platform.dart';

class PermissionPolicy {
  static Set<WorkoutDataType> readable(PermissionReport report) => report
      .states
      .entries
      .where(
        (e) => e.value == AccessState.granted || e.value == AccessState.unknown,
      )
      .map((e) => e.key)
      .toSet();
}
