import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:fieldforce/main.dart';
import 'package:fieldforce/models/geo_tag.dart';
import 'package:fieldforce/screens/main_shell.dart';
import 'package:fieldforce/services/device_service.dart';

/// Fake camera/GPS for widget tests; no physical device is required.
class FakeDevice extends DeviceService {
  bool locationOff = false;

  @override
  Future<Uint8List?> takePhoto({bool selfie = false}) async => base64Decode(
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

  test('GeoTag formats coordinates consistently', () {
    expect(GeoTag.formatCoordinates(17.4933, 78.3996),
        '17.4933° N, 78.3996° E');
    expect(GeoTag.formatCoordinates(-17.4933, -78.3996),
        '17.4933° S, 78.3996° W');
  });

  test('Fake device returns a photo and a location for form tests', () async {
    final photo = await device.takePhoto();
    final location = await device.currentLocation();

    expect(photo, isNotNull);
    expect(photo, isNotEmpty);
    expect(location.latitude, 17.4933);
    expect(location.longitude, 78.3996);
    expect(location.accuracy, 8);
  });

  testWidgets('Employee app shows the five main navigation tabs',
      (WidgetTester tester) async {
    await tester.pumpWidget(const FieldForceApp(home: MainShell()));
    await tester.pump(const Duration(milliseconds: 400));

    for (final label in [
      'Home',
      'Visits',
      'Attendance',
      'Performance',
      'Profile',
    ]) {
      expect(find.text(label), findsWidgets);
    }
  });

  testWidgets('Attendance remains blocked without live face verification',
      (WidgetTester tester) async {
    await tester.pumpWidget(const FieldForceApp(home: MainShell()));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('Check in now'), findsOneWidget);
    await tester.tap(find.text('Check in now'));
    await tester.pump();

    expect(find.text('Attendance verification unavailable'), findsOneWidget);
    expect(find.textContaining('live face-matching and liveness'), findsOneWidget);
    expect(find.textContaining('No attendance record was created'), findsOneWidget);
  });

  testWidgets('New visit form validates required fields before submission',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1170, 2532);
    tester.view.devicePixelRatio = 3;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(const FieldForceApp(home: MainShell()));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.text('Visits'));
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byType(FloatingActionButton));
    await tester.pump(const Duration(milliseconds: 300));

    expect(find.text('New field visit'), findsOneWidget);
    await tester.tap(find.text('Submit for approval'));
    await tester.pump();

    expect(find.text('Enter the outlet name'), findsOneWidget);
    expect(find.text('Required for orders'), findsOneWidget);
  });
}
