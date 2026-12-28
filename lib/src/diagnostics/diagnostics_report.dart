import '../models/value.dart';
import '../models/workout.dart';
import '../platform/workout_platform.dart';

class DiagnosticsReport extends JsonValue {
  DiagnosticsReport({
    required this.platform,
    required this.available,
    required Set<WorkoutDataType> supportedTypes,
    required this.permissions,
    required this.historyAuthorized,
    required this.backgroundAuthorized,
    List<String> issues = const [],
  }) : supportedTypes = Set.unmodifiable(supportedTypes),
       issues = List.unmodifiable(issues);
  final HealthPlatform platform;
  final bool available;
  final Set<WorkoutDataType> supportedTypes;
  final PermissionReport permissions;
  final bool historyAuthorized;
  final bool backgroundAuthorized;
  final List<String> issues;
  @override
  Map<String, Object?> toJson() => {
    'platform': platform.name,
    'available': available,
    'supportedTypes': supportedTypes.map((t) => t.name).toList()..sort(),
    'permissions': permissions.toJson(),
    'historyAuthorized': historyAuthorized,
    'backgroundAuthorized': backgroundAuthorized,
    'issues': issues,
  };
  factory DiagnosticsReport.fromJson(Map<String, Object?> json) =>
      DiagnosticsReport(
        platform: HealthPlatform.values.byName(json['platform']! as String),
        available: json['available']! as bool,
        supportedTypes: (json['supportedTypes']! as List)
            .map((e) => WorkoutDataType.values.byName(e as String))
            .toSet(),
        permissions: PermissionReport.fromJson(jsonMap(json['permissions'])),
        historyAuthorized: json['historyAuthorized']! as bool,
        backgroundAuthorized: json['backgroundAuthorized']! as bool,
        issues: List<String>.from(json['issues']! as List),
      );
}

class WorkoutBridgeException implements Exception {
  const WorkoutBridgeException(this.code, {this.diagnostic});
  final String code;
  final String? diagnostic;
  @override
  String toString() => diagnostic == null
      ? 'WorkoutBridgeException($code)'
      : 'WorkoutBridgeException($code: $diagnostic)';
}
