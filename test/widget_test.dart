import 'package:flutter_test/flutter_test.dart';
import 'package:habitarc/main.dart';
import 'package:flutter/material.dart';
void main() {
  testWidgets('App loads placeholder smoke test', (WidgetTester tester) async {
    await tester.pumpWidget(const HabitArcApp());
    expect(find.text('HabitArc — coming soon'), findsOneWidget);
  });
}
