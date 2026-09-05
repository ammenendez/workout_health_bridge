import 'package:workout_health_bridge/workout_health_bridge.dart';

final start = DateTime.parse('2026-09-05T06:24:00-03:00');
final end = start.add(const Duration(minutes: 30));
final source = WorkoutSource(
  platform: HealthPlatform.healthConnect,
  application: 'Garmin Connect',
  applicationId: 'synthetic.garmin',
);
RawWorkout session({
  String id = 'synthetic-1',
  double? distance = 5370,
  bool running = true,
}) => RawWorkout(
  id: id,
  source: source,
  start: start,
  end: end,
  distanceMeters: distance,
  running: running,
);
List<MetricRecord> speedRecords({int interval = 10, double speed = 10.74}) => [
  for (var i = 0; i <= 1800; i += interval)
    MetricRecord(
      id: 'speed-series',
      type: WorkoutDataType.speed,
      unit: MetricUnit.kilometersPerHour,
      value: speed,
      start: start.add(Duration(seconds: i)),
      end: start.add(Duration(seconds: i)),
      source: source,
    ),
];
MetricRecord metric(
  WorkoutDataType type,
  MetricUnit unit,
  double value, {
  DateTime? from,
  DateTime? to,
  WorkoutSource? origin,
  String id = 'metric',
}) => MetricRecord(
  id: id,
  type: type,
  unit: unit,
  value: value,
  start: from ?? start,
  end: to ?? end,
  source: origin ?? source,
);

class FakePlatform extends WorkoutPlatform {
  bool available = true;
  bool history = false;
  bool background = false;
  bool repeatedToken = false;
  bool throwRead = false;
  bool throwMetrics = false;
  bool throwRoute = false;
  bool throwAvailable = false;
  int requests = 0;
  List<RawWorkout> sessions = [session()];
  List<MetricRecord> metrics = speedRecords();
  Map<WorkoutDataType, AccessState> states = {};
  List<String?> tokens = [];
  RouteResult route = RouteResult(RouteStatus.noData);
  ChangePage changes = ChangePage(nextToken: 'next', hasMore: false);
  @override
  HealthPlatform platform = HealthPlatform.healthConnect;
  @override
  Set<WorkoutDataType> get supportedTypes => WorkoutDataType.values.toSet();
  @override
  Future<bool> isAvailable() async {
    if (throwAvailable) throw StateError('sensitive');
    return available;
  }

  @override
  Future<PermissionReport> permissions(
    Set<WorkoutDataType> types, {
    bool request = false,
  }) async {
    if (request) requests++;
    return PermissionReport({
      for (final t in types) t: states[t] ?? AccessState.granted,
    });
  }

  @override
  Future<WorkoutPage> readSessions(
    DateTime start,
    DateTime end, {
    String? pageToken,
  }) async {
    if (throwRead) throw StateError('sensitive');
    tokens.add(pageToken);
    if (repeatedToken) return WorkoutPage(sessions, nextToken: 'repeat');
    if (sessions.length < 2) return WorkoutPage(sessions);
    return pageToken == null
        ? WorkoutPage([sessions.first], nextToken: 'page-2')
        : WorkoutPage(sessions.skip(1).toList(), nextToken: '');
  }

  @override
  Future<RawWorkout?> readSession(String id) async =>
      sessions.where((s) => s.id == id).firstOrNull;
  @override
  Future<List<MetricRecord>> readMetrics(
    RawWorkout workout,
    Set<WorkoutDataType> types,
  ) async {
    if (throwMetrics) throw StateError('sensitive');
    return metrics.where((m) => types.contains(m.type)).toList();
  }

  @override
  Future<RouteResult> readRoute(
    RawWorkout workout, {
    bool requestConsent = false,
  }) async {
    if (throwRoute) throw StateError('sensitive');
    return route;
  }

  @override
  Future<bool> historyAuthorized() async => history;
  @override
  Future<bool> requestHistory() async => history = true;
  @override
  Future<bool> backgroundAuthorized() async => background;
  @override
  Future<bool> requestBackground() async => background = true;
  @override
  Future<String?> createChangesToken(Set<WorkoutDataType> types) async =>
      'initial';
  @override
  Future<ChangePage?> readChanges(String token) async => changes;
}
