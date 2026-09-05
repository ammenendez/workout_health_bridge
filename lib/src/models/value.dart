import 'package:collection/collection.dart';

abstract class JsonValue {
  const JsonValue();
  Map<String, Object?> toJson();
  @override
  bool operator ==(Object other) =>
      other.runtimeType == runtimeType &&
      other is JsonValue &&
      const DeepCollectionEquality().equals(toJson(), other.toJson());
  @override
  int get hashCode => const DeepCollectionEquality().hash(toJson());
  // Deliberately no payload-bearing toString.
}

Map<String, Object?> jsonMap(Object? value) =>
    Map<String, Object?>.from(value! as Map);
DateTime jsonDate(Object? value) {
  final text = value! as String;
  if (!RegExp(r'(Z|[+-]\d{2}:\d{2})$').hasMatch(text)) {
    throw const FormatException('An ISO 8601 timezone is required');
  }
  return DateTime.parse(text).toUtc();
}

double? number(Object? value) => (value as num?)?.toDouble();
void nonNegative(num? value, String field) {
  if (value != null && (!value.isFinite || value < 0)) {
    throw ArgumentError('Invalid $field');
  }
}

Object? freezeJson(Object? value) {
  if (value == null || value is String || value is bool) return value;
  if (value is num && value.isFinite) return value;
  if (value is List) return List<Object?>.unmodifiable(value.map(freezeJson));
  if (value is Map<String, Object?>) {
    return Map<String, Object?>.unmodifiable(
      value.map((k, v) => MapEntry(k, freezeJson(v))),
    );
  }
  throw ArgumentError('Metadata must contain finite JSON values');
}
