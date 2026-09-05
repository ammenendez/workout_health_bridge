import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:workout_health_bridge_example/main.dart';

void main() {
  testWidgets('demo renders synthetic running workout and local JSON', (
    tester,
  ) async {
    await tester.pumpWidget(const WorkoutDemo());
    await tester.tap(find.text('Usar corrida simulada'));
    await tester.pumpAndSettle();
    expect(find.textContaining('5370.0 m'), findsOneWidget);
    await tester.ensureVisible(find.text('Ver JSON'));
    await tester.tap(find.text('Ver JSON'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.textContaining('"schemaVersion": 1'), findsOneWidget);
    await tester.tap(find.text('Fechar'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });
}
