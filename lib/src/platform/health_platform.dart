import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:health/health.dart' as h;
import '../models/workout.dart';
import 'workout_platform.dart';

/// Adapter to the audited, locally bundled health package.
class HealthWorkoutPlatform extends WorkoutPlatform {
  HealthWorkoutPlatform({
    h.Health? health,
    TargetPlatform? targetPlatform,
    MethodChannel channel = const MethodChannel('workout_health_bridge'),
  }) : _health = health ?? h.Health(),
       _target = targetPlatform ?? defaultTargetPlatform,
       _channel = channel;
  final h.Health _health;
  final TargetPlatform _target;
  final MethodChannel _channel;
  bool get _android => _target == TargetPlatform.android;
  @override
  HealthPlatform get platform =>
      _android ? HealthPlatform.healthConnect : HealthPlatform.healthKit;
  Map<WorkoutDataType, h.HealthDataType> get _types => {
    WorkoutDataType.session: h.HealthDataType.WORKOUT,
    WorkoutDataType.laps: h.HealthDataType.WORKOUT,
    WorkoutDataType.distance: _android
        ? h.HealthDataType.DISTANCE_DELTA
        : h.HealthDataType.DISTANCE_WALKING_RUNNING,
    WorkoutDataType.speed: _android
        ? h.HealthDataType.SPEED
        : h.HealthDataType.RUNNING_SPEED,
    if (_android) WorkoutDataType.cadence: h.HealthDataType.STEP_CADENCE,
    if (_android)
      WorkoutDataType.elevationGain: h.HealthDataType.ELEVATION_GAIN,
    WorkoutDataType.heartRate: h.HealthDataType.HEART_RATE,
    WorkoutDataType.calories: h.HealthDataType.ACTIVE_ENERGY_BURNED,
    WorkoutDataType.steps: h.HealthDataType.STEPS,
    WorkoutDataType.route: h.HealthDataType.WORKOUT_ROUTE,
  };
  @override
  Set<WorkoutDataType> get supportedTypes => Set.unmodifiable(_types.keys);
  @override
  Future<bool> isAvailable() async {
    if (kIsWeb ||
        (_target != TargetPlatform.android && _target != TargetPlatform.iOS)) {
      return false;
    }
    return _android
        ? await _health.isHealthConnectAvailable()
        : await _channel.invokeMethod<bool>('isAvailable') ?? false;
  }

  @override
  Future<PermissionReport> permissions(
    Set<WorkoutDataType> types, {
    bool request = false,
  }) async {
    final nativeTypes = types
        .where(_types.containsKey)
        .map((t) => _types[t]!)
        .toSet()
        .toList();
    if (request && nativeTypes.isNotEmpty) {
      await _health.requestAuthorization(
        nativeTypes,
        permissions: List.filled(nativeTypes.length, h.HealthDataAccess.READ),
      );
    }
    final states = <WorkoutDataType, AccessState>{};
    for (final type in types) {
      final mapped = _types[type];
      if (mapped == null) {
        states[type] = AccessState.unsupported;
        continue;
      }
      final granted = await _health.hasPermissions(
        [mapped],
        permissions: [h.HealthDataAccess.READ],
      );
      states[type] = !_android || granted == null
          ? AccessState.unknown
          : granted
          ? AccessState.granted
          : AccessState.denied;
    }
    return PermissionReport(states);
  }

  WorkoutSource _source(h.HealthDataPoint p) {
    final id = p.sourceId.isNotEmpty ? p.sourceId : p.sourceName;
    return WorkoutSource(
      platform: platform,
      applicationId: id,
      application: p.sourceName.isNotEmpty ? p.sourceName : id,
      device: p.deviceModel,
    );
  }

  Future<RawWorkout> _session(h.HealthDataPoint p) async {
    final v = p.value as h.WorkoutHealthValue;
    final details =
        await _channel.invokeMapMethod<String, Object?>('readDetails', {
          'id': p.uuid,
        }) ??
        {};
    final laps = ((details['laps'] as List?) ?? []).map((e) {
      final lap = Map<String, Object?>.from(e as Map);
      return WorkoutLap(
        startedAt: DateTime.fromMillisecondsSinceEpoch(
          lap['startedAt']! as int,
          isUtc: true,
        ),
        endedAt: DateTime.fromMillisecondsSinceEpoch(
          lap['endedAt']! as int,
          isUtc: true,
        ),
        distanceMeters: (lap['distanceMeters'] as num?)?.toDouble(),
      );
    }).toList();
    // Android totals are intentionally read as independent records by the bridge.
    return RawWorkout(
      id: p.uuid,
      source: _source(p),
      start: p.dateFrom.toUtc(),
      end: p.dateTo.toUtc(),
      running:
          v.workoutActivityType == h.HealthWorkoutActivityType.RUNNING ||
          v.workoutActivityType ==
              h.HealthWorkoutActivityType.RUNNING_TREADMILL,
      distanceMeters: !_android && v.totalDistanceUnit == h.HealthDataUnit.METER
          ? _nonNegativeFinite(v.totalDistance)
          : null,
      calories: !_android &&
              v.totalEnergyBurnedUnit == h.HealthDataUnit.KILOCALORIE
          ? _nonNegativeFinite(v.totalEnergyBurned)
          : null,
      steps: !_android ? _nonNegativeInt(v.totalSteps) : null,
      laps: laps,
      activeDurationSeconds: (details['activeDurationSeconds'] as num?)
          ?.toDouble(),
      elevationGainMeters: (details['elevationGainMeters'] as num?)?.toDouble(),
    );
  }

  double? _nonNegativeFinite(num? value) {
    final result = value?.toDouble();
    return result != null && result.isFinite && result >= 0 ? result : null;
  }

  int? _nonNegativeInt(int? value) =>
      value != null && value >= 0 ? value : null;

  @override
  Future<WorkoutPage> readSessions(
    DateTime start,
    DateTime end, {
    String? pageToken,
  }) async {
    if (pageToken != null && pageToken.isNotEmpty) {
      throw ArgumentError('health drains native pages internally');
    }
    final data = await _health.getHealthDataFromTypes(
      types: [h.HealthDataType.WORKOUT],
      startTime: start,
      endTime: end,
    );
    final sessions = <RawWorkout>[];
    for (final point in data) {
      sessions.add(await _session(point));
    }
    return WorkoutPage(sessions);
  }

  @override
  Future<RawWorkout?> readSession(String id) async {
    final point = await _health.getHealthDataByUUID(
      uuid: id,
      type: h.HealthDataType.WORKOUT,
    );
    return point == null ? null : _session(point);
  }

  @override
  Future<List<MetricRecord>> readMetrics(
    RawWorkout workout,
    Set<WorkoutDataType> types,
  ) async {
    final result = <MetricRecord>[];
    for (final type in types.where(
      (t) =>
          t != WorkoutDataType.session &&
          t != WorkoutDataType.laps &&
          t != WorkoutDataType.route &&
          _types.containsKey(t),
    )) {
      final points = await _health.getHealthDataFromTypes(
        types: [_types[type]!],
        startTime: workout.start,
        endTime: workout.end,
      );
      for (final p in points) {
        final v = p.value;
        if (v is! h.NumericHealthValue) continue;
        final unit = switch (p.unit) {
          h.HealthDataUnit.METER => MetricUnit.meters,
          h.HealthDataUnit.METER_PER_SECOND => MetricUnit.metersPerSecond,
          h.HealthDataUnit.BEATS_PER_MINUTE => MetricUnit.bpm,
          h.HealthDataUnit.KILOCALORIE => MetricUnit.kilocalories,
          h.HealthDataUnit.COUNT =>
            type == WorkoutDataType.cadence
                ? MetricUnit.stepsPerMinute
                : MetricUnit.count,
          _ => throw const FormatException('Unsupported native unit'),
        };
        result.add(
          MetricRecord(
            id: p.uuid,
            type: type,
            unit: unit,
            value: v.numericValue.toDouble(),
            start: p.dateFrom.toUtc(),
            end: p.dateTo.toUtc(),
            source: _source(p),
          ),
        );
      }
    }
    return result;
  }

  @override
  Future<RouteResult> readRoute(
    RawWorkout workout, {
    bool requestConsent = false,
  }) async {
    if (!_android || requestConsent) {
      final data = await _channel.invokeListMethod<Object?>(
        _android ? 'requestRouteConsent' : 'readRoute',
        {'id': workout.id},
      );
      if (data == null) {
        return RouteResult(
          _android ? RouteStatus.consentDenied : RouteStatus.noData,
        );
      }
      final locations = data.map((e) {
        final point = Map<String, Object?>.from(e! as Map);
        return RoutePoint(
          timestamp: DateTime.fromMillisecondsSinceEpoch(
            point['timestamp']! as int,
            isUtc: true,
          ),
          latitude: (point['latitude']! as num).toDouble(),
          longitude: (point['longitude']! as num).toDouble(),
          altitudeMeters: (point['altitudeMeters'] as num?)?.toDouble(),
          horizontalAccuracyMeters: (point['horizontalAccuracyMeters'] as num?)
              ?.toDouble(),
        );
      }).toList();
      return RouteResult(
        locations.isEmpty ? RouteStatus.noData : RouteStatus.available,
        locations,
      );
    }
    final points = await _health.getHealthDataFromTypes(
      types: [h.HealthDataType.WORKOUT_ROUTE],
      startTime: workout.start,
      endTime: workout.end,
    );
    final route = <RoutePoint>[];
    var consent = false;
    for (final p in points) {
      if (p.metadata?['workout_uuid'] != workout.id && p.uuid != workout.id) {
        continue;
      }
      if (p.metadata?['route_requires_consent'] == true) consent = true;
      if (p.value case final h.WorkoutRouteHealthValue value) {
        route.addAll(
          value.locations.map(
            (p) => RoutePoint(
              timestamp: p.timestamp,
              latitude: p.latitude,
              longitude: p.longitude,
              altitudeMeters: p.altitude,
              horizontalAccuracyMeters:
                  p.horizontalAccuracy != null && p.horizontalAccuracy! >= 0
                  ? p.horizontalAccuracy
                  : null,
            ),
          ),
        );
      }
    }
    route.sort((a, b) => a.timestamp.compareTo(b.timestamp));
    return RouteResult(
      consent
          ? RouteStatus.consentRequired
          : route.isEmpty
          ? RouteStatus.noData
          : RouteStatus.available,
      route,
    );
  }

  @override
  Future<bool> historyAuthorized() async =>
      !_android || await _health.isHealthDataHistoryAuthorized();
  @override
  Future<bool> requestHistory() async =>
      _android &&
      await _health.isHealthDataHistoryAvailable() &&
      await _health.requestHealthDataHistoryAuthorization();
  @override
  Future<bool> backgroundAuthorized() async =>
      _android && await _health.isHealthDataInBackgroundAuthorized();
  @override
  Future<bool> requestBackground() async =>
      _android &&
      await _health.isHealthDataInBackgroundAvailable() &&
      await _health.requestHealthDataInBackgroundAuthorization();
  @override
  Future<String?> createChangesToken(Set<WorkoutDataType> types) async {
    if (!_android) return null;
    final token = await _health.getChangesToken(
      types: types
          .where(_types.containsKey)
          .map((t) => _types[t]!)
          .toSet()
          .toList(),
    );
    if (token == null || token.isEmpty) throw StateError('changesTokenFailed');
    return token;
  }

  @override
  Future<ChangePage?> readChanges(String token) async {
    if (!_android) return null;
    final response = await _health.getChanges(changesToken: token);
    if (response == null) throw StateError('changesReadFailed');
    return ChangePage(
      nextToken: response.nextChangesToken,
      hasMore: response.hasMore,
      expired: response.changesTokenExpired,
      updatedIds: response.upsertedDataPoints
          .where((p) => p.type == h.HealthDataType.WORKOUT)
          .map((p) => p.uuid)
          .toSet()
          .toList(),
      deletedIds: response.deletedRecordIds,
      metricsChanged:
          response.deletedRecordIds.isNotEmpty ||
          response.changes.any((c) => c.dataType != h.HealthDataType.WORKOUT),
    );
  }
}
