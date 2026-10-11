import 'package:flutter_test/flutter_test.dart';
import 'package:habitarc/main.dart';

void main() {
  testWidgets('App loads smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const HabitArcApp());
    expect(find.byType(HabitArcApp), findsOneWidget);
  });
}
