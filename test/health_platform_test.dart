import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:health/health.dart' as h;
import 'package:workout_health_bridge/src/platform/health_platform.dart';
import 'package:workout_health_bridge/workout_health_bridge.dart';
import 'fixtures/fake_platform.dart';

class FakeHealth extends h.Health {
  bool? granted = true;
  bool available = true;
  List<h.HealthDataAccess>? requestedAccess;
  List<h.HealthDataType> requestedTypes = [];
  Map<h.HealthDataType, List<h.HealthDataPoint>> points = {};
  h.HealthChangesResponse? changes;
  @override
  Future<bool> isHealthConnectAvailable() async => available;
  @override
  Future<bool?> hasPermissions(
    List<h.HealthDataType> types, {
    List<h.HealthDataAccess>? permissions,
  }) async => granted;
  @override
  Future<bool> requestAuthorization(
    List<h.HealthDataType> types, {
    List<h.HealthDataAccess>? permissions,
  }) async {
    requestedAccess = permissions;
    requestedTypes = types;
    return true;
  }

  @override
  Future<List<h.HealthDataPoint>> getHealthDataFromTypes({
    required List<h.HealthDataType> types,
    Map<h.HealthDataType, h.HealthDataUnit>? preferredUnits,
    required DateTime startTime,
    required DateTime endTime,
    List<h.RecordingMethod> recordingMethodsToFilter = const [],
  }) async => types.expand((t) => points[t] ?? <h.HealthDataPoint>[]).toList();
  @override
  Future<h.HealthDataPoint?> getHealthDataByUUID({
    required String uuid,
    required h.HealthDataType type,
  }) async => points[type]?.where((p) => p.uuid == uuid).firstOrNull;
  @override
  Future<bool> isHealthDataHistoryAuthorized() async => true;
  @override
  Future<bool> isHealthDataHistoryAvailable() async => true;
  @override
  Future<bool> requestHealthDataHistoryAuthorization() async => true;
  @override
  Future<bool> isHealthDataInBackgroundAuthorized() async => true;
  @override
  Future<bool> isHealthDataInBackgroundAvailable() async => true;
  @override
  Future<bool> requestHealthDataInBackgroundAuthorization() async => true;
  @override
  Future<String?> getChangesToken({
    required List<h.HealthDataType> types,
  }) async => 'token';
  @override
  Future<h.HealthChangesResponse?> getChanges({
    required String changesToken,
    bool includeSelf = false,
  }) async => changes;
}

h.HealthDataPoint point(
  h.HealthDataType type,
  h.HealthValue value,
  h.HealthDataUnit unit, {
  Map<String, dynamic>? metadata,
  String id = 'id',
  String sourceId = 'synthetic.garmin',
  String sourceName = 'Garmin',
}) => h.HealthDataPoint(
  uuid: id,
  value: value,
  type: type,
  unit: unit,
  dateFrom: start,
  dateTo: end,
  sourcePlatform: h.HealthPlatformType.googleHealthConnect,
  sourceDeviceId: 'unknown',
  sourceId: sourceId,
  sourceName: sourceName,
  metadata: metadata,
);
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('workout_health_bridge');
  late FakeHealth health;
  late HealthWorkoutPlatform platform;
  setUp(() {
    health = FakeHealth();
    platform = HealthWorkoutPlatform(
      health: health,
      targetPlatform: TargetPlatform.android,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (call) async =>
              call.method == 'readDetails' ? <String, Object?>{} : true,
        );
  });
  tearDown(
    () => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null),
  );
  test(
    'Android availability; desktop unsupported; HealthKit availability',
    () async {
      expect(await platform.isAvailable(), true);
      expect(
        await HealthWorkoutPlatform(
          health: health,
          targetPlatform: TargetPlatform.linux,
        ).isAvailable(),
        false,
      );
      expect(
        await HealthWorkoutPlatform(
          health: health,
          targetPlatform: TargetPlatform.iOS,
        ).isAvailable(),
        true,
      );
    },
  );
  test(
    'requests exactly READ and reports unsupported/denied/unknown',
    () async {
      final report = await platform.permissions({
        WorkoutDataType.session,
        WorkoutDataType.heartRate,
        WorkoutDataType.elevation,
      }, request: true);
      expect(health.requestedAccess, [
        h.HealthDataAccess.READ,
        h.HealthDataAccess.READ,
      ]);
      expect(report.states[WorkoutDataType.elevation], AccessState.unsupported);
      health.granted = false;
      expect(
        (await platform.permissions({
          WorkoutDataType.session,
        })).states.values.single,
        AccessState.denied,
      );
      health.granted = null;
      expect(
        (await platform.permissions({
          WorkoutDataType.session,
        })).states.values.single,
        AccessState.unknown,
      );
      final ios = HealthWorkoutPlatform(
        health: health,
        targetPlatform: TargetPlatform.iOS,
      );
      expect(ios.supportedTypes, contains(WorkoutDataType.speed));
      expect(ios.supportedTypes, isNot(contains(WorkoutDataType.cadence)));
    },
  );
  test(
    'session mapping, no cross-origin Android totals, fractional iOS totals',
    () async {
      health.points[h.HealthDataType.WORKOUT] = [
        point(
          h.HealthDataType.WORKOUT,
          h.WorkoutHealthValue(
            workoutActivityType: h.HealthWorkoutActivityType.RUNNING,
            totalDistance: 5370.5,
            totalDistanceUnit: h.HealthDataUnit.METER,
            totalEnergyBurned: 320.5,
            totalEnergyBurnedUnit: h.HealthDataUnit.KILOCALORIE,
            totalSteps: 5200,
          ),
          h.HealthDataUnit.NO_UNIT,
        ),
      ];
      expect(
        (await platform.readSessions(
          start,
          end,
        )).workouts.single.distanceMeters,
        isNull,
      );
      expect(
        (await platform.readSession('id'))!.source.applicationId,
        'synthetic.garmin',
      );
      expect(await platform.readSession('absent'), isNull);
      await expectLater(
        platform.readSessions(start, end, pageToken: 'not-supported'),
        throwsArgumentError,
      );
      final ios = HealthWorkoutPlatform(
        health: health,
        targetPlatform: TargetPlatform.iOS,
      );
      final session = (await ios.readSession('id'))!;
      expect(session.distanceMeters, 5370.5);
      expect(session.calories, 320.5);
      expect(session.steps, 5200);
    },
  );
  test('metric units, source fallback and series mapping', () async {
    final pairs = {
      h.HealthDataType.SPEED: h.HealthDataUnit.METER_PER_SECOND,
      h.HealthDataType.HEART_RATE: h.HealthDataUnit.BEATS_PER_MINUTE,
      h.HealthDataType.DISTANCE_DELTA: h.HealthDataUnit.METER,
      h.HealthDataType.ACTIVE_ENERGY_BURNED: h.HealthDataUnit.KILOCALORIE,
      h.HealthDataType.STEPS: h.HealthDataUnit.COUNT,
      h.HealthDataType.STEP_CADENCE: h.HealthDataUnit.COUNT,
    };
    for (final entry in pairs.entries) {
      health.points[entry.key] = [
        point(
          entry.key,
          h.NumericHealthValue(numericValue: 10),
          entry.value,
          sourceId: '',
          sourceName: 'origin',
        ),
      ];
    }
    final result = await platform.readMetrics(
      session(),
      platform.supportedTypes,
    );
    expect(result, hasLength(6));
    expect(result.every((r) => r.source.applicationId == 'origin'), true);
    expect(
      result.singleWhere((r) => r.type == WorkoutDataType.cadence).unit,
      MetricUnit.stepsPerMinute,
    );
    health.points[h.HealthDataType.SPEED] = [
      point(
        h.HealthDataType.SPEED,
        h.NumericHealthValue(numericValue: 10),
        h.HealthDataUnit.UNKNOWN_UNIT,
      ),
    ];
    await expectLater(
      platform.readMetrics(session(), {WorkoutDataType.speed}),
      throwsFormatException,
    );
  });
  test('route no data, consent, data and one-time native response', () async {
    expect((await platform.readRoute(session())).status, RouteStatus.noData);
    health.points[h.HealthDataType.WORKOUT_ROUTE] = [
      point(
        h.HealthDataType.WORKOUT_ROUTE,
        h.WorkoutRouteHealthValue(locations: []),
        h.HealthDataUnit.NO_UNIT,
        metadata: {
          'workout_uuid': 'synthetic-1',
          'route_requires_consent': true,
        },
      ),
    ];
    expect(
      (await platform.readRoute(session())).status,
      RouteStatus.consentRequired,
    );
    health.points[h.HealthDataType.WORKOUT_ROUTE] = [
      point(
        h.HealthDataType.WORKOUT_ROUTE,
        h.WorkoutRouteHealthValue(
          locations: [
            h.WorkoutRouteLocation(
              latitude: 0,
              longitude: 0,
              timestamp: start,
              altitude: 10,
              horizontalAccuracy: 2,
            ),
          ],
        ),
        h.HealthDataUnit.NO_UNIT,
        metadata: {'workout_uuid': 'synthetic-1'},
      ),
    ];
    expect(
      (await platform.readRoute(session())).points.single.altitudeMeters,
      10,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          channel,
          (call) async => [
            {
              'timestamp': start.millisecondsSinceEpoch,
              'latitude': 0.0,
              'longitude': 0.0,
            },
          ],
        );
    expect(
      (await platform.readRoute(session(), requestConsent: true)).status,
      RouteStatus.available,
    );
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (call) async => null);
    expect(
      (await platform.readRoute(session(), requestConsent: true)).status,
      RouteStatus.consentRequired,
    );
  });
  test('history/background and changes metadata', () async {
    expect(await platform.historyAuthorized(), true);
    expect(await platform.requestHistory(), true);
    expect(await platform.backgroundAuthorized(), true);
    expect(await platform.requestBackground(), true);
    expect(
      await platform.createChangesToken({WorkoutDataType.session}),
      'token',
    );
    await expectLater(platform.readChanges('token'), throwsStateError);
    final ios = HealthWorkoutPlatform(
      health: health,
      targetPlatform: TargetPlatform.iOS,
    );
    expect(await ios.readChanges('token'), isNull);
    expect(await ios.createChangesToken({WorkoutDataType.session}), isNull);
    health.changes = h.HealthChangesResponse(
      changes: [
        h.HealthChange.fromMethodChannel({
          'type': 'delete',
          'recordId': 'deleted',
        }),
      ],
      nextChangesToken: 'next',
      hasMore: false,
      changesTokenExpired: false,
    );
    final changes = (await platform.readChanges('token'))!;
    expect(changes.deletedIds, ['deleted']);
    expect(changes.metricsChanged, true);
  });
}
