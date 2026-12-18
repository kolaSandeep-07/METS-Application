import 'package:fieldforce_team_lead/main.dart';
import 'package:fieldforce_team_lead/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('Team Lead data starts empty rather than loading demo fixtures', () {
    final data = FieldForceData();
    addTearDown(data.dispose);

    expect(data.employees, isEmpty);
    expect(data.visits, isEmpty);
    expect(data.recommendations, isEmpty);
    expect(data.leadName, 'Team Lead');
  });

  testWidgets('login requires a registered work email before sending a request', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(410, 880);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const FieldForceApp());
    await tester.tap(find.text('Sign in'));
    await tester.pumpAndSettle();

    expect(find.text('Enter your work email.'), findsOneWidget);
    expect(find.text('Team Lead secure sign in'), findsOneWidget);
    expect(find.text('Continue to face check'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('login screen identifies password as required credential', (
    tester,
  ) async {
    await tester.pumpWidget(const FieldForceApp());

    expect(find.text('Work email'), findsOneWidget);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('Match'), findsNothing);
    expect(find.text('No match'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
