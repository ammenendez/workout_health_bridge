import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:workout_health_bridge_example/main.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  testWidgets(
    'synthetic mode executes on a target without reading health data',
    (tester) async {
      await tester.pumpWidget(const WorkoutDemo());
      await tester.tap(find.text('Usar corrida simulada'));
      await tester.pumpAndSettle();
      expect(find.textContaining('5370.0 m'), findsOneWidget);
    },
  );
}
