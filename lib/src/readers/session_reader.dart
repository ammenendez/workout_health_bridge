import '../diagnostics/diagnostics_report.dart';
import '../platform/workout_platform.dart';

class SessionReader {
  SessionReader(this.platform);
  final WorkoutPlatform platform;
  Future<List<RawWorkout>> read(DateTime start, DateTime end) async {
    final result = <RawWorkout>[];
    final seen = <String>{};
    String? token;
    do {
      final page = await platform.readSessions(start, end, pageToken: token);
      result.addAll(
        page.workouts.where(
          (w) => w.running && !w.start.isBefore(start) && w.start.isBefore(end),
        ),
      );
      token = page.nextToken;
      if (token != null && token.isNotEmpty && !seen.add(token)) {
        throw const WorkoutBridgeException('repeatedPageToken');
      }
    } while (token != null && token.isNotEmpty);
    // Avoid repeated enrichment work when pages overlap.
    return {
      for (final w in result)
        (w.source.platform, w.source.applicationId, w.id): w,
    }.values.toList();
  }
}
