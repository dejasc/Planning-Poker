import 'package:flutter_test/flutter_test.dart';

import 'package:planning_poker_app/main.dart';

void main() {
  testWidgets('Entry screen keeps the first screen to a single action card', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const PlanningPokerApp());

    expect(find.text('Start a session'), findsOneWidget);
    expect(find.text('Create Session as Host'), findsOneWidget);
    expect(find.text('Join Session as Participant'), findsOneWidget);
  });
}
