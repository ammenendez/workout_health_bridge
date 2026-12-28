import 'deduplication/deduplicator.dart';
import 'diagnostics/diagnostics_report.dart';
import 'models/workout.dart';
import 'normalization/workout_normalizer.dart';
import 'permissions/permission_policy.dart';
import 'platform/health_platform.dart';
import 'platform/workout_platform.dart';
import 'readers/session_reader.dart';

class WorkoutHealthBridge {
  WorkoutHealthBridge({WorkoutPlatform? platform, DateTime Function()? clock})
    : _platform = platform ?? HealthWorkoutPlatform(),
      _clock = clock ?? DateTime.now;
  final WorkoutPlatform _platform;
  final DateTime Function() _clock;
  Set<WorkoutDataType> _requested = {WorkoutDataType.session};
  final Set<String> _issues = {};
  static const defaultDataTypes = {
    WorkoutDataType.session,
    WorkoutDataType.distance,
  };

  Future<T> _guard<T>(String code, Future<T> Function() operation) async {
    try {
      return await operation();
    } on WorkoutBridgeException {
      rethrow;
    } catch (error) {
      _issues.add(code);
      final diagnostic = error is ArgumentError
          ? error.message.toString()
          : error.runtimeType.toString();
      throw WorkoutBridgeException(code, diagnostic: diagnostic);
    }
  }

  Future<bool> isAvailable() =>
      _guard('availabilityFailed', _platform.isAvailable);
  Future<PermissionReport> requestPermissions({
    Set<WorkoutDataType> dataTypes = defaultDataTypes,
  }) async {
    if (!dataTypes.contains(WorkoutDataType.session)) {
      throw ArgumentError('Session permission is required');
    }
    if (!await isAvailable()) throw const WorkoutBridgeException('unavailable');
    _requested = Set.of(dataTypes);
    return _guard(
      'permissionRequestFailed',
      () => _platform.permissions(_requested, request: true),
    );
  }

  Future<PermissionReport> checkPermissions({
    Set<WorkoutDataType>? dataTypes,
  }) => _guard(
    'permissionCheckFailed',
    () => _platform.permissions(dataTypes ?? _requested),
  );

  Future<Set<WorkoutDataType>> _readable(Set<WorkoutDataType>? types) async {
    if (!await isAvailable()) throw const WorkoutBridgeException('unavailable');
    final report = await checkPermissions(dataTypes: types ?? _requested);
    final readable = PermissionPolicy.readable(report);
    if (!readable.contains(WorkoutDataType.session)) {
      throw const WorkoutBridgeException('sessionPermissionDenied');
    }
    return readable;
  }

  /// Returns sessions whose start lies within [start, end), with complete durations.
  /// For restart/background callers, pass dataTypes explicitly (no permission UI).
  Future<List<RunningWorkout>> getRunningWorkouts({
    required DateTime start,
    required DateTime end,
    Set<WorkoutDataType>? dataTypes,
  }) async {
    if (!end.isAfter(start)) throw ArgumentError('end must follow start');
    final readable = await _readable(dataTypes);
    if (_platform.platform == HealthPlatform.healthConnect &&
        start.isBefore(_clock().toUtc().subtract(const Duration(days: 30))) &&
        !await _guard('historyCheckFailed', _platform.historyAuthorized)) {
      // Conservative: grant-time boundary cannot be reconstructed by this library.
      throw const WorkoutBridgeException('historyPermissionRequired');
    }
    final raw = await _guard(
      'sessionReadFailed',
      () => SessionReader(_platform).read(start.toUtc(), end.toUtc()),
    );
    final result = <RunningWorkout>[];
    for (final session in raw) {
      result.add(await _normalize(session, readable));
    }
    return WorkoutDeduplicator.workouts(result)
      ..sort((a, b) => a.startedAt.compareTo(b.startedAt));
  }

  Future<RunningWorkout?> getWorkoutById(
    String externalId, {
    Set<WorkoutDataType>? dataTypes,
  }) async {
    if (externalId.isEmpty) throw ArgumentError('ID is required');
    final readable = await _readable(dataTypes);
    final session = await _guard(
      'sessionReadFailed',
      () => _platform.readSession(externalId),
    );
    return session == null || !session.running
        ? null
        : _normalize(session, readable);
  }

  Future<RunningWorkout> _normalize(
    RawWorkout session,
    Set<WorkoutDataType> readable,
  ) async {
    final records = <MetricRecord>[];
    final warnings = <String>[];
    for (final type in readable.where(
      (t) => t != WorkoutDataType.session && t != WorkoutDataType.route,
    )) {
      try {
        records.addAll(await _platform.readMetrics(session, {type}));
      } catch (_) {
        warnings.add('metricReadFailed:${type.name}');
        _issues.add('metricReadFailed:${type.name}');
      }
    }
    RouteResult? route;
    if (readable.contains(WorkoutDataType.route)) {
      try {
        route = await _platform.readRoute(session);
      } catch (_) {
        route = RouteResult(RouteStatus.unavailable);
        warnings.add('routeReadFailed');
      }
    }
    return _guard(
      'normalizationFailed',
      () async => WorkoutNormalizer().normalize(
        session,
        records,
        route: route,
        warnings: warnings,
      ),
    );
  }

  /// Explicit foreground user action; never automatically prompts while syncing.
  Future<RouteResult> requestWorkoutRoute(String id) async {
    if (id.isEmpty) throw ArgumentError('ID is required');
    await _readable(null);
    final session = await _guard(
      'sessionReadFailed',
      () => _platform.readSession(id),
    );
    if (session == null) return RouteResult(RouteStatus.noData);
    return _guard(
      'routeReadFailed',
      () => _platform.readRoute(session, requestConsent: true),
    );
  }

  Future<bool> requestHistoryPermission() =>
      _guard('historyRequestFailed', _platform.requestHistory);
  Future<bool> requestBackgroundPermission() =>
      _guard('backgroundRequestFailed', _platform.requestBackground);
  Future<String?> createChangesToken({
    Set<WorkoutDataType> dataTypes = defaultDataTypes,
  }) async {
    final readable = await _readable(dataTypes);
    return _guard(
      'changesTokenFailed',
      () => _platform.createChangesToken(readable),
    );
  }

  Future<ChangePage?> getChanges(String token) {
    if (token.isEmpty) throw ArgumentError('Token is required');
    return _guard('changesReadFailed', () => _platform.readChanges(token));
  }

  Future<DiagnosticsReport> diagnostics() async {
    final available = await isAvailable();
    return DiagnosticsReport(
      platform: _platform.platform,
      available: available,
      supportedTypes: _platform.supportedTypes,
      permissions: available ? await checkPermissions() : PermissionReport({}),
      historyAuthorized:
          available &&
          await _guard('historyCheckFailed', _platform.historyAuthorized),
      backgroundAuthorized:
          available &&
          await _guard('backgroundCheckFailed', _platform.backgroundAuthorized),
      issues: _issues.toList(),
    );
  }
}
