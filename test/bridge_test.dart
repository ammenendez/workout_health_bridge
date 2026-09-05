import 'package:flutter_test/flutter_test.dart';
import 'package:workout_health_bridge/workout_health_bridge.dart';
import 'fixtures/fake_platform.dart';

void main() {
  late FakePlatform platform;
  late WorkoutHealthBridge bridge;
  setUp(() {
    platform = FakePlatform();
    bridge = WorkoutHealthBridge(platform: platform, clock: () => end);
  });
  Future<List<RunningWorkout>> read() => bridge.getRunningWorkouts(
    start: start,
    end: end,
    dataTypes: WorkoutHealthBridge.defaultDataTypes,
  );
  test('availability and partial permissions preserve session', () async {
    platform.states[WorkoutDataType.heartRate] = AccessState.denied;
    expect(await bridge.isAvailable(), true);
    final report = await bridge.requestPermissions();
    expect(report.isPartial, true);
    expect(report.canReadSessions, true);
    expect((await read()).single.distanceMeters, 5370);
    expect(platform.requests, 1);
    expect(PermissionReport.fromJson(report.toJson()).states, report.states);
  });
  test('unavailable returns false and reads fail explicitly', () async {
    platform.available = false;
    expect(await bridge.isAvailable(), false);
    await expectLater(
      read(),
      throwsA(
        isA<WorkoutBridgeException>().having(
          (e) => e.code,
          'code',
          'unavailable',
        ),
      ),
    );
    await expectLater(
      bridge.requestPermissions(),
      throwsA(isA<WorkoutBridgeException>()),
    );
    expect((await bridge.diagnostics()).available, false);
  });
  test('permission rejection blocks read', () async {
    platform.states[WorkoutDataType.session] = AccessState.denied;
    await expectLater(read(), throwsA(isA<WorkoutBridgeException>()));
    expect(platform.tokens, isEmpty);
  });
  test('iOS indeterminate permission still permits attempted read', () async {
    platform.platform = HealthPlatform.healthKit;
    platform.states[WorkoutDataType.session] = AccessState.unknown;
    expect(await read(), hasLength(1));
  });
  test('multiple sessions, duplicate pages, non-running filtered', () async {
    platform.sessions = [
      session(),
      session(),
      session(id: 'second'),
      session(id: 'walking', running: false),
    ];
    expect(await read(), hasLength(2));
    expect(platform.tokens, [null, 'page-2']);
  });
  test('sessions selected by half-open start period', () async {
    platform.sessions = [
      session(),
      RawWorkout(
        id: 'outside',
        source: source,
        start: end,
        end: end.add(const Duration(minutes: 5)),
      ),
    ];
    expect(await read(), hasLength(1));
  });
  test('repeated pagination tokens fail instead of looping', () async {
    platform.repeatedToken = true;
    await expectLater(
      read(),
      throwsA(
        isA<WorkoutBridgeException>().having(
          (e) => e.code,
          'code',
          'repeatedPageToken',
        ),
      ),
    );
  });
  test('get by id, missing id, non-running', () async {
    expect(
      (await bridge.getWorkoutById('synthetic-1'))!.externalId,
      'synthetic-1',
    );
    expect(await bridge.getWorkoutById('missing'), isNull);
    platform.sessions = [session(running: false)];
    expect(await bridge.getWorkoutById('synthetic-1'), isNull);
  });
  test(
    'history gate requests explicitly; background never automatic',
    () async {
      final old = start.subtract(const Duration(days: 40));
      await expectLater(
        bridge.getRunningWorkouts(start: old, end: end),
        throwsA(isA<WorkoutBridgeException>()),
      );
      expect(await bridge.requestHistoryPermission(), true);
      expect(
        await bridge.getRunningWorkouts(start: old, end: end),
        hasLength(1),
      );
      expect(await bridge.requestBackgroundPermission(), true);
      expect((await bridge.diagnostics()).backgroundAuthorized, true);
    },
  );
  test('safe failure codes; metrics fail without losing session', () async {
    platform.throwMetrics = true;
    final result = (await read()).single;
    expect(result.distanceMeters, 5370);
    expect(result.metadata['warnings'], isNotEmpty);
    expect(
      (await bridge.diagnostics()).toJson().toString(),
      isNot(contains('sensitive')),
    );
    platform.throwRead = true;
    await expectLater(
      read(),
      throwsA(
        isA<WorkoutBridgeException>().having(
          (e) => e.toString(),
          'redacted',
          isNot(contains('sensitive')),
        ),
      ),
    );
  });
  test('availability errors become typed diagnostics', () async {
    platform.throwAvailable = true;
    await expectLater(
      bridge.isAvailable(),
      throwsA(isA<WorkoutBridgeException>()),
    );
  });
  test('route optional, no data, consent and route errors', () async {
    await bridge.requestPermissions(
      dataTypes: {WorkoutDataType.session, WorkoutDataType.route},
    );
    expect(
      (await bridge.getRunningWorkouts(
        start: start,
        end: end,
      )).single.routeStatus,
      RouteStatus.noData,
    );
    expect((await read()).single.routeStatus, RouteStatus.notRequested);
    platform.route = RouteResult(RouteStatus.consentRequired);
    expect(
      (await bridge.requestWorkoutRoute('synthetic-1')).status,
      RouteStatus.consentRequired,
    );
    expect(
      (await bridge.requestWorkoutRoute('missing')).status,
      RouteStatus.noData,
    );
    platform.throwRoute = true;
    expect(
      (await bridge.getRunningWorkouts(
        start: start,
        end: end,
      )).single.routeStatus,
      RouteStatus.unavailable,
    );
  });
  test(
    'incremental pages expose deletions, expiry and metric refresh',
    () async {
      expect(await bridge.createChangesToken(), 'initial');
      platform.changes = ChangePage(
        nextToken: 'next',
        hasMore: true,
        updatedIds: ['synthetic-1'],
        deletedIds: ['removed'],
        metricsChanged: true,
      );
      final changes = (await bridge.getChanges('initial'))!;
      expect(changes.hasMore, true);
      expect(changes.deletedIds, ['removed']);
      expect(ChangePage.fromJson(changes.toJson()).toJson(), changes.toJson());
      platform.changes = ChangePage(
        nextToken: '',
        hasMore: false,
        expired: true,
      );
      expect((await bridge.getChanges('next'))!.expired, true);
    },
  );
  test('diagnostics JSON round trip', () async {
    final report = await bridge.diagnostics();
    expect(DiagnosticsReport.fromJson(report.toJson()), report);
  });
  test('invalid inputs are rejected', () async {
    await expectLater(
      bridge.getRunningWorkouts(start: end, end: start),
      throwsArgumentError,
    );
    await expectLater(bridge.getWorkoutById(''), throwsArgumentError);
    await expectLater(bridge.requestWorkoutRoute(''), throwsArgumentError);
    await expectLater(
      bridge.requestPermissions(dataTypes: {}),
      throwsArgumentError,
    );
    expect(() => bridge.getChanges(''), throwsArgumentError);
  });
}
