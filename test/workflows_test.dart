import 'package:fieldforce_team_lead/main.dart';
import 'package:fieldforce_team_lead/models.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> tap(WidgetTester tester, String label) async {
  final target = find.text(label);
  await tester.ensureVisible(target.first);
  await tester.tap(target.first);
  await tester.pumpAndSettle();
}

Future<void> tab(WidgetTester tester, String label) async {
  await tester.tap(find.widgetWithText(NavigationDestination, label));
  await tester.pumpAndSettle();
}

Future<void> openFaceCheck(
  WidgetTester tester, {
  String teamLeadId = 'TL-DEMO-001',
  String? password,
}) async {
  tester.view.physicalSize = const Size(410, 880);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(const FieldForceApp());
  await tester.enterText(find.byType(TextFormField).at(0), teamLeadId);
  if (password != null) {
    await tester.enterText(find.byType(TextFormField).at(1), password);
  }
  await tap(tester, 'Continue to face check');
}

Future<void> signIn(WidgetTester tester, {bool retry = false}) async {
  await openFaceCheck(tester);
  if (retry) {
    await tap(tester, 'No match');
    expect(find.text('Face not matched'), findsOneWidget);
    await tap(tester, 'Try again');
  }
  await tap(tester, 'Match');
  expect(find.text('Face matched'), findsOneWidget);
  await tap(tester, 'Open Team Lead app');
  expect(find.text('Review 5 pending visits'), findsOneWidget);
}

void main() {
  testWidgets('any test ID and password advance to face verification', (
    tester,
  ) async {
    await openFaceCheck(
      tester,
      teamLeadId: 'fake lead 99',
      password: 'anything',
    );
    expect(find.text('Face verification'), findsOneWidget);
  });

  testWidgets('an empty Team Lead ID stays on the login screen', (
    tester,
  ) async {
    await openFaceCheck(tester, teamLeadId: '   ', password: 'anything');
    expect(find.text('Enter a Team Lead ID.'), findsOneWidget);
    expect(find.text('Face verification'), findsNothing);
  });

  testWidgets('denied camera permission keeps the demo sign-in usable', (
    tester,
  ) async {
    const channel = MethodChannel('plugins.flutter.io/camera');
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      expect(call.method, 'availableCameras');
      throw PlatformException(code: 'CameraAccessDenied');
    });
    addTearDown(() => messenger.setMockMethodCallHandler(channel, null));
    await openFaceCheck(tester);
    await tap(tester, 'Start camera');
    expect(
      find.text(
        'Camera permission was denied. Allow camera access for this app and try again.',
      ),
      findsOneWidget,
    );
    expect(find.text('Face matched'), findsNothing);
    await tap(tester, 'Match');
    expect(find.text('Face matched'), findsOneWidget);
  });

  test('only valid decisions update the visit counters and targets', () {
    final data = FieldForceData();
    addTearDown(data.dispose);
    final flagged = data.visits.firstWhere((visit) => visit.needsAttention);
    final lakshmi = data.visits.firstWhere((visit) => visit.id == 'FV-2290');
    expect(data.decide(flagged, VisitStatus.approved), isFalse);
    expect(data.decide(flagged, VisitStatus.escalated), isFalse);
    expect(
      data.decide(lakshmi, VisitStatus.correction, reason: 'Photo', notes: ' '),
      isFalse,
    );
    expect(data.decide(lakshmi, VisitStatus.approved), isTrue);
    expect(data.decide(lakshmi, VisitStatus.approved), isFalse);
    expect(data.fieldVisits, 329);
    expect(data.count(VisitStatus.pending), 4);
    expect(data.salesInLakhs, closeTo(17.446, .0001));
  });

  testWidgets(
    'face failure can retry and approval returns to updated reviews',
    (tester) async {
      await signIn(tester, retry: true);
      await tap(tester, 'Review 5 pending visits');
      await tap(tester, 'Lakshmi Agencies, Miyapur');
      expect(find.text('Visit #FV-2290'), findsOneWidget);
      await tap(tester, 'Approve');
      expect(find.text('Visit approved'), findsOneWidget);
      expect(find.text('Audit history'), findsOneWidget);
      await tap(tester, 'Back to reviews');
      expect(find.text('Pending · 4'), findsOneWidget);
      await tap(tester, 'Approved');
      expect(find.text('Lakshmi Agencies, Miyapur'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('the location mismatch can be escalated from Home', (
    tester,
  ) async {
    await signIn(tester);
    await tap(tester, 'New Bharat Traders, Madhapur');
    expect(find.text('Approve'), findsNothing);
    await tap(tester, 'Escalate to Admin');
    await tap(tester, 'Send to Admin');
    expect(find.text('Select a reason.'), findsOneWidget);
    await tap(tester, 'Location does not match');
    await tester.enterText(
      find.byType(TextFormField),
      'Sample evidence was captured 1.8 km away.',
    );
    await tap(tester, 'Send to Admin');
    expect(find.text('Sent to Admin'), findsOneWidget);
    await tap(tester, 'Back to reviews');
    expect(find.text('Pending · 4'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('team filters and employee review scope follow navigation', (
    tester,
  ) async {
    await signIn(tester);
    await tab(tester, 'Team');
    await tap(tester, 'Not in');
    expect(find.text('Kiran Rao'), findsOneWidget);
    expect(find.text('Ravi Kumar'), findsNothing);
    await tap(tester, 'All');
    await tap(tester, 'Map');
    expect(find.text('4 employees on duty'), findsOneWidget);
    await tap(tester, 'Ravi Kumar');
    await tap(tester, 'Review pending visits');
    expect(find.text('Pending · 2'), findsOneWidget);
    expect(find.text('Green Mart, Nizampet'), findsOneWidget);
    expect(find.text('Om Sai Stores, Kondapur'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('payroll recommendations update the employee and monthly tally', (
    tester,
  ) async {
    await signIn(tester);
    await tap(tester, 'Payroll');
    expect(find.text('2 of 6 submitted'), findsOneWidget);
    await tap(tester, 'Ravi Kumar');
    await tap(tester, 'Submit recommendation');
    expect(
      find.text('Recommendation for Ravi Kumar submitted'),
      findsOneWidget,
    );
    expect(find.text('3 of 6 submitted'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  for (final (action, reason, submit, result) in [
    (
      'Request correction',
      'Photo is unclear',
      'Send back to Ravi',
      'Sent back to Ravi',
    ),
    ('Reject', 'Duplicate visit', 'Reject visit', 'Visit rejected'),
  ]) {
    testWidgets('$action validates and records an audit outcome', (
      tester,
    ) async {
      await signIn(tester);
      await tap(tester, 'Review 5 pending visits');
      await tap(tester, 'Lakshmi Agencies, Miyapur');
      await tap(tester, action);
      await tap(tester, reason);
      await tester.enterText(
        find.byType(TextFormField),
        'Please see the attached visit evidence.',
      );
      await tester.tap(
        find.widgetWithText(
          action == 'Reject' ? OutlinedButton : FilledButton,
          submit,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text(result), findsOneWidget);
      expect(find.text('Audit history'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
