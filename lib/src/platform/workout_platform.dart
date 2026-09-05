import '../models/workout.dart';
import '../models/value.dart';

enum WorkoutDataType {
  session,
  distance,
  speed,
  heartRate,
  calories,
  steps,
  elevation,
  elevationGain,
  cadence,
  route,
  laps,
}

enum AccessState { granted, denied, unknown, unsupported }

class PermissionReport extends JsonValue {
  PermissionReport(Map<WorkoutDataType, AccessState> states)
    : states = Map.unmodifiable(states);
  final Map<WorkoutDataType, AccessState> states;
  bool get canReadSessions =>
      states[WorkoutDataType.session] == AccessState.granted;
  bool get isPartial =>
      states.values.contains(AccessState.granted) &&
      states.values.any((s) => s != AccessState.granted);
  @override
  Map<String, Object?> toJson() =>
      states.map((k, v) => MapEntry(k.name, v.name));
  factory PermissionReport.fromJson(Map<String, Object?> json) =>
      PermissionReport(
        json.map(
          (k, v) => MapEntry(
            WorkoutDataType.values.byName(k),
            AccessState.values.byName(v! as String),
          ),
        ),
      );
}

class MetricRecord {
  MetricRecord({
    required this.id,
    required this.type,
    required this.unit,
    required this.value,
    required this.start,
    required this.end,
    required this.source,
  }) {
    if (id.isEmpty ||
        end.isBefore(start) ||
        !value.isFinite ||
        (unit != MetricUnit.metersElevation && value < 0)) {
      throw ArgumentError('Invalid metric record');
    }
  }
  final String id;
  final WorkoutDataType type;
  final MetricUnit unit;
  final double value;
  final DateTime start;
  final DateTime end;
  final WorkoutSource source;
}

class RawWorkout {
  RawWorkout({
    required this.id,
    required this.source,
    required this.start,
    required this.end,
    this.running = true,
    this.distanceMeters,
    this.calories,
    this.steps,
    this.activeDurationSeconds,
    this.elevationGainMeters,
    List<WorkoutLap> laps = const [],
  }) : laps = List.unmodifiable(laps);
  final String id;
  final WorkoutSource source;
  final DateTime start;
  final DateTime end;
  final bool running;
  final double? distanceMeters;
  final double? calories;
  final int? steps;
  final double? activeDurationSeconds;
  final double? elevationGainMeters;
  final List<WorkoutLap> laps;
}

class WorkoutPage {
  WorkoutPage(List<RawWorkout> workouts, {this.nextToken})
    : workouts = List.unmodifiable(workouts);
  final List<RawWorkout> workouts;
  final String? nextToken;
}

class RouteResult extends JsonValue {
  RouteResult(this.status, [List<RoutePoint> points = const []])
    : points = List.unmodifiable(points);
  final RouteStatus status;
  final List<RoutePoint> points;
  @override
  Map<String, Object?> toJson() => {
    'status': status.name,
    'points': points.map((p) => p.toJson()).toList(),
  };
  factory RouteResult.fromJson(Map<String, Object?> json) => RouteResult(
    RouteStatus.values.byName(json['status']! as String),
    (json['points']! as List)
        .map((p) => RoutePoint.fromJson(jsonMap(p)))
        .toList(),
  );
}

class ChangePage extends JsonValue {
  ChangePage({
    required this.nextToken,
    required this.hasMore,
    this.expired = false,
    List<String> updatedIds = const [],
    List<String> deletedIds = const [],
    this.metricsChanged = false,
  }) : updatedIds = List.unmodifiable(updatedIds),
       deletedIds = List.unmodifiable(deletedIds);
  final String nextToken;
  final bool hasMore;
  final bool expired;
  final List<String> updatedIds;
  final List<String> deletedIds;
  final bool metricsChanged;
  @override
  Map<String, Object?> toJson() => {
    'nextToken': nextToken,
    'hasMore': hasMore,
    'expired': expired,
    'updatedIds': updatedIds,
    'deletedIds': deletedIds,
    'metricsChanged': metricsChanged,
  };
  factory ChangePage.fromJson(Map<String, Object?> json) => ChangePage(
    nextToken: json['nextToken']! as String,
    hasMore: json['hasMore']! as bool,
    expired: json['expired']! as bool,
    updatedIds: List<String>.from(json['updatedIds']! as List),
    deletedIds: List<String>.from(json['deletedIds']! as List),
    metricsChanged: json['metricsChanged']! as bool,
  );
}

/// Injectable boundary. Implementations must not log health payloads.
abstract class WorkoutPlatform {
  HealthPlatform get platform;
  Set<WorkoutDataType> get supportedTypes;
  Future<bool> isAvailable();
  Future<PermissionReport> permissions(
    Set<WorkoutDataType> types, {
    bool request = false,
  });
  Future<WorkoutPage> readSessions(
    DateTime start,
    DateTime end, {
    String? pageToken,
  });
  Future<RawWorkout?> readSession(String id);
  Future<List<MetricRecord>> readMetrics(
    RawWorkout workout,
    Set<WorkoutDataType> types,
  );
  Future<RouteResult> readRoute(
    RawWorkout workout, {
    bool requestConsent = false,
  });
  Future<bool> historyAuthorized();
  Future<bool> requestHistory();
  Future<bool> backgroundAuthorized();
  Future<bool> requestBackground();
  Future<String?> createChangesToken(Set<WorkoutDataType> types);
  Future<ChangePage?> readChanges(String token);
}
