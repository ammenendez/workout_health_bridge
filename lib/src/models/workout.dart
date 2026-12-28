import 'value.dart';

enum HealthPlatform {
  healthConnect,
  healthKit;

  String get wireName =>
      this == healthConnect ? 'health_connect' : 'health_kit';
  static HealthPlatform fromWire(String value) => switch (value) {
    'health_connect' => healthConnect,
    'health_kit' => healthKit,
    _ => throw const FormatException('Unknown health platform'),
  };
}

enum MetricUnit {
  meters,
  kilometers,
  metersPerSecond,
  kilometersPerHour,
  bpm,
  kilocalories,
  calories,
  count,
  metersElevation,
  stepsPerMinute,
}

enum RouteStatus {
  notRequested,
  available,
  noData,
  consentRequired,
  consentDenied,
  unavailable,
}

class WorkoutSource extends JsonValue {
  final HealthPlatform platform;
  final String application;
  final String applicationId;
  final String? device;
  WorkoutSource({
    required this.platform,
    required this.application,
    required this.applicationId,
    this.device,
  }) {
    if (applicationId.isEmpty || application.isEmpty) {
      throw ArgumentError('Source is required');
    }
  }
  factory WorkoutSource.fromJson(Map<String, Object?> json) {
    return WorkoutSource(
      platform: HealthPlatform.fromWire(json['platform']! as String),
      application: json['application'] as String,
      applicationId: json['applicationId'] as String,
      device: json['device'] as String?,
    );
  }
  @override
  Map<String, Object?> toJson() => {
    'platform': platform.wireName,
    'application': application,
    'applicationId': applicationId,
    'device': device,
  };
}

class MetricSample extends JsonValue {
  final DateTime timestamp;
  final double value;
  final MetricUnit unit;
  final WorkoutSource source;
  final String recordId;
  MetricSample({
    required DateTime timestamp,
    required this.value,
    required this.unit,
    required this.source,
    required this.recordId,
  }) : timestamp = timestamp.toUtc() {
    if (!value.isFinite || (unit != MetricUnit.metersElevation && value < 0)) {
      throw ArgumentError('Invalid sample');
    }
    if (recordId.isEmpty) throw ArgumentError('Record ID is required');
  }
  factory MetricSample.fromJson(Map<String, Object?> json) {
    return MetricSample(
      timestamp: jsonDate(json['timestamp']),
      value: number(json['value'])!,
      unit: MetricUnit.values.byName(json['unit']! as String),
      source: WorkoutSource.fromJson(jsonMap(json['source'])),
      recordId: json['recordId'] as String,
    );
  }
  @override
  Map<String, Object?> toJson() => {
    'timestamp': timestamp.toUtc().toIso8601String(),
    'value': value,
    'unit': unit.name,
    'source': source.toJson(),
    'recordId': recordId,
  };
}

class RoutePoint extends JsonValue {
  final DateTime timestamp;
  final double latitude;
  final double longitude;
  final double? altitudeMeters;
  final double? horizontalAccuracyMeters;
  RoutePoint({
    required DateTime timestamp,
    required this.latitude,
    required this.longitude,
    this.altitudeMeters,
    this.horizontalAccuracyMeters,
  }) : timestamp = timestamp.toUtc() {
    if (!latitude.isFinite ||
        latitude.abs() > 90 ||
        !longitude.isFinite ||
        longitude.abs() > 180) {
      throw ArgumentError('Invalid coordinates');
    }
    if (altitudeMeters != null && !altitudeMeters!.isFinite) {
      throw ArgumentError('Invalid altitude');
    }
    nonNegative(horizontalAccuracyMeters, 'accuracy');
  }
  factory RoutePoint.fromJson(Map<String, Object?> json) {
    return RoutePoint(
      timestamp: jsonDate(json['timestamp']),
      latitude: number(json['latitude'])!,
      longitude: number(json['longitude'])!,
      altitudeMeters: number(json['altitudeMeters']),
      horizontalAccuracyMeters: number(json['horizontalAccuracyMeters']),
    );
  }
  @override
  Map<String, Object?> toJson() => {
    'timestamp': timestamp.toUtc().toIso8601String(),
    'latitude': latitude,
    'longitude': longitude,
    'altitudeMeters': altitudeMeters,
    'horizontalAccuracyMeters': horizontalAccuracyMeters,
  };
}

class WorkoutLap extends JsonValue {
  final DateTime startedAt;
  final DateTime endedAt;
  final double? distanceMeters;
  final double? paceSecondsPerKm;
  final bool estimated;
  WorkoutLap({
    required DateTime startedAt,
    required DateTime endedAt,
    required this.distanceMeters,
    this.paceSecondsPerKm,
    this.estimated = false,
  }) : startedAt = startedAt.toUtc(),
       endedAt = endedAt.toUtc() {
    if (!endedAt.isAfter(startedAt)) {
      throw ArgumentError('Invalid lap interval');
    }
    nonNegative(distanceMeters, 'distance');
    nonNegative(paceSecondsPerKm, 'pace');
  }
  factory WorkoutLap.fromJson(Map<String, Object?> json) {
    return WorkoutLap(
      startedAt: jsonDate(json['startedAt']),
      endedAt: jsonDate(json['endedAt']),
      distanceMeters: number(json['distanceMeters']),
      paceSecondsPerKm: number(json['paceSecondsPerKm']),
      estimated: json['estimated'] as bool,
    );
  }
  @override
  Map<String, Object?> toJson() => {
    'startedAt': startedAt.toUtc().toIso8601String(),
    'endedAt': endedAt.toUtc().toIso8601String(),
    'distanceMeters': distanceMeters,
    'paceSecondsPerKm': paceSecondsPerKm,
    'estimated': estimated,
  };
}

class HeartRate extends JsonValue {
  final double? averageBpm;
  final double? maximumBpm;
  final List<MetricSample> samples;
  HeartRate({
    this.averageBpm,
    this.maximumBpm,
    List<MetricSample> samples = const [],
  }) : samples = List.unmodifiable(samples) {
    nonNegative(averageBpm, 'average BPM');
    nonNegative(maximumBpm, 'maximum BPM');
    if (samples.any((s) => s.unit != MetricUnit.bpm)) {
      throw ArgumentError('Expected BPM');
    }
    if (averageBpm != null && maximumBpm != null && averageBpm! > maximumBpm!) {
      throw ArgumentError('Invalid heart rate summary');
    }
  }
  factory HeartRate.fromJson(Map<String, Object?> json) {
    return HeartRate(
      averageBpm: number(json['averageBpm']),
      maximumBpm: number(json['maximumBpm']),
      samples: ((json['samples'] as List?) ?? [])
          .map((e) => MetricSample.fromJson(jsonMap(e)))
          .toList(),
    );
  }
  @override
  Map<String, Object?> toJson() => {
    'averageBpm': averageBpm,
    'maximumBpm': maximumBpm,
    'samples': samples.map((e) => e.toJson()).toList(),
  };
}

class Elevation extends JsonValue {
  final double? totalGainMeters;
  final List<MetricSample> samples;
  Elevation({this.totalGainMeters, List<MetricSample> samples = const []})
    : samples = List.unmodifiable(samples) {
    nonNegative(totalGainMeters, 'elevation gain');
    if (samples.any((s) => s.unit != MetricUnit.metersElevation)) {
      throw ArgumentError('Expected elevation meters');
    }
  }
  factory Elevation.fromJson(Map<String, Object?> json) {
    return Elevation(
      totalGainMeters: number(json['totalGainMeters']),
      samples: ((json['samples'] as List?) ?? [])
          .map((e) => MetricSample.fromJson(jsonMap(e)))
          .toList(),
    );
  }
  @override
  Map<String, Object?> toJson() => {
    'totalGainMeters': totalGainMeters,
    'samples': samples.map((e) => e.toJson()).toList(),
  };
}

class Cadence extends JsonValue {
  final double? averageStepsPerMinute;
  final List<MetricSample> samples;
  Cadence({this.averageStepsPerMinute, List<MetricSample> samples = const []})
    : samples = List.unmodifiable(samples) {
    nonNegative(averageStepsPerMinute, 'cadence');
    if (samples.any((s) => s.unit != MetricUnit.stepsPerMinute)) {
      throw ArgumentError('Expected cadence');
    }
  }
  factory Cadence.fromJson(Map<String, Object?> json) {
    return Cadence(
      averageStepsPerMinute: number(json['averageStepsPerMinute']),
      samples: ((json['samples'] as List?) ?? [])
          .map((e) => MetricSample.fromJson(jsonMap(e)))
          .toList(),
    );
  }
  @override
  Map<String, Object?> toJson() => {
    'averageStepsPerMinute': averageStepsPerMinute,
    'samples': samples.map((e) => e.toJson()).toList(),
  };
}

class RunningWorkout extends JsonValue {
  final String externalId;
  final WorkoutSource source;
  final DateTime startedAt;
  final DateTime endedAt;
  final double durationSeconds;
  final double? activeDurationSeconds;
  final double? distanceMeters;
  final double? averageSpeedMetersPerSecond;
  final double? averagePaceSecondsPerKm;
  final HeartRate? heartRate;
  final List<MetricSample> speedSamples;
  final Elevation? elevation;
  final List<WorkoutLap> laps;
  final List<RoutePoint> route;
  final RouteStatus routeStatus;
  final double? calories;
  final int? steps;
  final Cadence? cadence;
  final Map<String, Object?> metadata;
  RunningWorkout({
    required this.externalId,
    required this.source,
    required DateTime startedAt,
    required DateTime endedAt,
    required this.durationSeconds,
    this.activeDurationSeconds,
    this.distanceMeters,
    this.averageSpeedMetersPerSecond,
    this.averagePaceSecondsPerKm,
    this.heartRate,
    List<MetricSample> speedSamples = const [],
    this.elevation,
    List<WorkoutLap> laps = const [],
    List<RoutePoint> route = const [],
    this.routeStatus = RouteStatus.notRequested,
    this.calories,
    this.steps,
    this.cadence,
    Map<String, Object?> metadata = const {},
  }) : startedAt = startedAt.toUtc(),
       endedAt = endedAt.toUtc(),
       speedSamples = List.unmodifiable(speedSamples),
       laps = List.unmodifiable(laps),
       route = List.unmodifiable(route),
       metadata = freezeJson(metadata)! as Map<String, Object?> {
    if (externalId.isEmpty || !endedAt.isAfter(startedAt)) {
      throw ArgumentError('Invalid workout identity or interval');
    }
    nonNegative(durationSeconds, 'duration');
    if ((durationSeconds - endedAt.difference(startedAt).inMicroseconds / 1e6)
            .abs() >
        0.001) {
      throw ArgumentError('Duration does not match interval');
    }
    nonNegative(activeDurationSeconds, 'active duration');
    if (activeDurationSeconds != null &&
        activeDurationSeconds! > durationSeconds) {
      throw ArgumentError('Invalid active duration');
    }
    nonNegative(distanceMeters, 'distance');
    nonNegative(averageSpeedMetersPerSecond, 'average speed');
    nonNegative(averagePaceSecondsPerKm, 'average pace');
    nonNegative(calories, 'calories');
    nonNegative(steps, 'steps');
    if (speedSamples.any((s) => s.unit != MetricUnit.metersPerSecond)) {
      throw ArgumentError('Expected meters per second');
    }
    for (final s in [
      ...speedSamples,
      ...?heartRate?.samples,
      ...?elevation?.samples,
      ...?cadence?.samples,
    ]) {
      if (s.timestamp.isBefore(startedAt) || s.timestamp.isAfter(endedAt)) {
        throw ArgumentError('Sample outside workout');
      }
    }
    if (route.any(
      (s) => s.timestamp.isBefore(startedAt) || s.timestamp.isAfter(endedAt),
    )) {
      throw ArgumentError('Route outside workout');
    }
    if (laps.any(
      (s) => s.startedAt.isBefore(startedAt) || s.endedAt.isAfter(endedAt),
    )) {
      throw ArgumentError('Lap outside workout');
    }
    if (route.isNotEmpty && routeStatus != RouteStatus.available) {
      throw ArgumentError('Inconsistent route status');
    }
  }
  factory RunningWorkout.fromJson(Map<String, Object?> json) {
    if (json['activityType'] != 'running' || json['schemaVersion'] != 1) {
      throw const FormatException('Unsupported workout schema');
    }
    return RunningWorkout(
      externalId: json['externalId'] as String,
      source: WorkoutSource.fromJson(jsonMap(json['source'])),
      startedAt: jsonDate(json['startedAt']),
      endedAt: jsonDate(json['endedAt']),
      durationSeconds: number(json['durationSeconds'])!,
      activeDurationSeconds: number(json['activeDurationSeconds']),
      distanceMeters: number(json['distanceMeters']),
      averageSpeedMetersPerSecond: number(json['averageSpeedMetersPerSecond']),
      averagePaceSecondsPerKm: number(json['averagePaceSecondsPerKm']),
      heartRate: json['heartRate'] == null
          ? null
          : HeartRate.fromJson(jsonMap(json['heartRate'])),
      speedSamples: ((json['speedSamples'] as List?) ?? [])
          .map((e) => MetricSample.fromJson(jsonMap(e)))
          .toList(),
      elevation: json['elevation'] == null
          ? null
          : Elevation.fromJson(jsonMap(json['elevation'])),
      laps: ((json['laps'] as List?) ?? [])
          .map((e) => WorkoutLap.fromJson(jsonMap(e)))
          .toList(),
      route: ((json['route'] as List?) ?? [])
          .map((e) => RoutePoint.fromJson(jsonMap(e)))
          .toList(),
      routeStatus: RouteStatus.values.byName(json['routeStatus']! as String),
      calories: number(json['calories']),
      steps: json['steps'] as int?,
      cadence: json['cadence'] == null
          ? null
          : Cadence.fromJson(jsonMap(json['cadence'])),
      metadata: jsonMap(json['metadata'] ?? <String, Object?>{}),
    );
  }
  @override
  Map<String, Object?> toJson() => {
    'schemaVersion': 1,
    'activityType': 'running',
    'externalId': externalId,
    'source': source.toJson(),
    'startedAt': startedAt.toUtc().toIso8601String(),
    'endedAt': endedAt.toUtc().toIso8601String(),
    'durationSeconds': durationSeconds,
    'activeDurationSeconds': activeDurationSeconds,
    'distanceMeters': distanceMeters,
    'averageSpeedMetersPerSecond': averageSpeedMetersPerSecond,
    'averagePaceSecondsPerKm': averagePaceSecondsPerKm,
    'heartRate': heartRate?.toJson(),
    'speedSamples': speedSamples.map((e) => e.toJson()).toList(),
    'elevation': elevation?.toJson(),
    'laps': laps.map((e) => e.toJson()).toList(),
    'route': route.map((e) => e.toJson()).toList(),
    'routeStatus': routeStatus.name,
    'calories': calories,
    'steps': steps,
    'cadence': cadence?.toJson(),
    'metadata': metadata,
  };
}
