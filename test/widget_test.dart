import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:prabhatha_vachanam/main.dart';

void main() {
  testWidgets('shows the Prabhatha Vachanam home screen', (tester) async {
    await tester.pumpWidget(const PrabhathaVachanamApp());

    expect(find.text('Prabhatha Vachanam'), findsOneWidget);
    expect(find.text('Daily Verse'), findsOneWidget);
    expect(find.byIcon(Icons.settings_outlined), findsOneWidget);

    await tester.drag(find.byType(ListView), const Offset(0, -500));
    await tester.pumpAndSettle();

    expect(find.text('Random Verse'), findsOneWidget);
    expect(find.byIcon(Icons.door_front_door_outlined), findsOneWidget);
  });
}
