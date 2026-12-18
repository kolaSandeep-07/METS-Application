import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fieldforce/main.dart';
import 'package:fieldforce/models/geo_tag.dart';
import 'package:fieldforce/screens/main_shell.dart';
import 'package:fieldforce/services/device_service.dart';
import 'package:fieldforce/utils/formatters.dart';

/// Pretend camera and GPS, because tests run on a computer.
class FakeDevice extends DeviceService {
  bool cancelCamera = false;
  bool locationOff = false;

  @override
  Future<Uint8List?> takePhoto({bool selfie = false}) async => cancelCamera
      ? null
      // The smallest possible PNG image: 1 x 1 pixel
      : base64Decode(
          'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
          'YPhfDwAChwGA60e6kgAAAABJRU5ErkJggg==',
        );

  @override
  Future<GeoTag> currentLocation() async {
    if (locationOff) throw const DeviceException('Location is off.');
    return GeoTag(
      latitude: 17.4933,
      longitude: 78.3996,
      accuracy: 8,
      time: DateTime.now(),
      place: 'Kukatpally',
      address: 'KPHB Colony, Kukatpally',
    );
  }
}

void main() {
  late FakeDevice device;
  setUp(() => DeviceService.instance = device = FakeDevice());

  testWidgets('App starts on Home and switches tabs', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(const FieldForceApp(home: MainShell()));

    // All 5 tabs are in the bottom bar.
    for (final label in [
      'Home',
      'Visits',
      'Attendance',
      'Performance',
      'Profile',
    ]) {
      expect(find.text(label), findsWidgets);
    }

    // Visits tab: all 6 visits, then the "Approved" filter leaves 2.
    await tester.tap(find.text('Visits'));
    await tester.pumpAndSettle();
    expect(find.text('Field visits'), findsOneWidget);
    expect(find.text('Lakshmi Agencies, Miyapur'), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Approved'));
    await tester.pumpAndSettle();
    expect(find.text('Balaji Kirana, Bachupally'), findsOneWidget);
    expect(find.text('Venkat Stores, JNTU Road'), findsOneWidget);
    expect(find.text('Lakshmi Agencies, Miyapur'), findsNothing);
  });

  testWidgets('Fix & resubmit moves a correction back to pending', (
    WidgetTester tester,
  ) async {
    // Phone-sized screen (390 x 844 logical pixels)
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const FieldForceApp(home: MainShell()));

    // Home -> tap the "Needs your attention" card -> Visit detail
    await tester.tap(find.text('Sri Sai Traders, Kukatpally'));
    await tester.pumpAndSettle();
    expect(find.text('Visit #FV-2291'), findsOneWidget);
    expect(find.text('Correction requested'), findsWidgets);

    // Detail -> Fix & resubmit -> form is pre-filled
    await tester.tap(find.text('Fix & resubmit'));
    await tester.pumpAndSettle();
    expect(find.text('Edit visit #FV-2291'), findsOneWidget);
    expect(find.text('Sri Sai Traders'), findsOneWidget);
    // It keeps its original time and place
    expect(
      find.text('Auto-tagged: Today 11:05 AM · KPHB Colony, Kukatpally'),
      findsOneWidget,
    );

    // Add the missing photo and submit
    await tester.ensureVisible(find.text('Camera'));
    await tester.tap(find.text('Camera'));
    await tester.pump();
    await tester.tap(find.text('Submit for approval'));
    await tester.pumpAndSettle();

    // Back on detail: now pending, with a new history entry
    expect(find.text('Visit #FV-2291'), findsOneWidget);
    expect(find.text('Pending'), findsOneWidget);
    expect(find.text('Resubmitted for approval'), findsOneWidget);
    expect(find.text('Fix & resubmit'), findsNothing);
  });

  testWidgets('New visit form validates, then adds the visit to the list', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const FieldForceApp(home: MainShell()));
    await tester.tap(find.text('Visits'));
    await tester.pumpAndSettle();
    device.locationOff = true;
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pumpAndSettle();
    expect(find.text('New field visit'), findsOneWidget);

    // Submitting an empty form shows the error messages
    await tester.tap(find.text('Submit for approval'));
    await tester.pump();
    expect(find.text('Enter the outlet name'), findsOneWidget);
    expect(find.text('Required for orders'), findsOneWidget);
    await tester.ensureVisible(find.text('Camera')); // scroll down
    await tester.pump();
    expect(find.text('Add at least 1 photo'), findsOneWidget);

    // Fill it in properly
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), 'Test Kirana');
    await tester.enterText(fields.at(2), '5000');
    await tester.ensureVisible(find.text('Camera'));
    await tester.tap(find.text('Camera'));
    await tester.pump();
    await tester.tap(find.text('Submit for approval'));
    await tester.pumpAndSettle();

    // Without a location it can't be submitted
    expect(find.text('New field visit'), findsOneWidget);
    device.locationOff = false;
    await tester.drag(find.byType(ListView).last, const Offset(0, 900));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();
    await tester.pump(const Duration(seconds: 5)); // let the message close
    await tester.pumpAndSettle();
    await tester.tap(find.text('Submit for approval'));
    await tester.pumpAndSettle();

    // Back on the list, the new visit is at the top as Pending
    expect(find.text('Field visits'), findsOneWidget);
    expect(find.text('Test Kirana, Kukatpally'), findsOneWidget);
  });

  testWidgets('Attendance stays blocked until server face verification exists', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const FieldForceApp(home: MainShell()));

    expect(find.text('Not checked in'), findsOneWidget);
    await tester.tap(find.text('Check in now'));
    await tester.pumpAndSettle();
    expect(find.text('Attendance verification unavailable'), findsOneWidget);
    expect(find.textContaining('live face-matching and liveness'), findsOneWidget);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();

    // No local attendance success is created by tapping either action.
    expect(find.text('Not checked in'), findsOneWidget);
    expect(find.text('Check in now'), findsOneWidget);
    expect(find.text('Check out'), findsNothing);

    await tester.tap(find.text('Attendance'));
    await tester.pumpAndSettle();
    expect(find.text('No attendance recorded yet'), findsOneWidget);
  });

  testWidgets('Login, face check, then Targets, Salary, Profile and log out', (
    WidgetTester tester,
  ) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const FieldForceApp());

    // An empty password is refused
    final next = find.text('Continue to face check');
    await tester.ensureVisible(next);
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text('Required'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField).at(1), 'anything');
    await tester.ensureVisible(next);
    await tester.pumpAndSettle();
    await tester.tap(next);
    await tester.pumpAndSettle();
    expect(find.text('Capture demo selfie'), findsOneWidget);

    // Cancelling the camera returns to the ready state.
    device.cancelCamera = true;
    await tester.tap(find.text('Capture demo selfie'));
    await tester.pumpAndSettle();
    expect(find.text('Capture demo selfie'), findsOneWidget);
    device.cancelCamera = false;

    // A successful camera capture is still not represented as a face match.
    await tester.tap(find.text('Capture demo selfie'));
    await tester.pumpAndSettle();
    expect(find.text('Demo capture received'), findsOneWidget);
    expect(find.text('Face match (not performed)'), findsOneWidget);
    expect(find.text('Liveness (not performed)'), findsOneWidget);
    expect(find.text('Continue demo'), findsOneWidget);
    await tester.tap(find.text('Continue demo'));
    await tester.pumpAndSettle();
    expect(find.text('Ravi Kumar'), findsOneWidget);

    await tester.tap(find.text('Performance'));
    await tester.pumpAndSettle();
    expect(find.text('62%'), findsOneWidget);
    expect(find.text('₹1.4L / ₹2L'), findsOneWidget);
    expect(find.text('22 / 24 days'), findsOneWidget);

    await tester.tap(find.text('Profile'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Salary statements'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Salary statements'));
    await tester.pumpAndSettle();
    expect(find.text('₹26,563'), findsOneWidget); // same total as the PDF
    await tester.tap(find.text('Oct'));
    await tester.pumpAndSettle();
    expect(find.text('₹26,120'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();

    await tester.ensureVisible(find.text('Log out'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Log out'));
    await tester.pumpAndSettle();
    expect(find.text('FieldForce'), findsOneWidget);
  });
}
