import 'dart:async';

import 'package:fieldforce_team_lead/field_work_data.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

class _MemoryStorage extends FieldWorkStorage {
  String? snapshot;

  @override
  Future<String?> read() async => snapshot;

  @override
  Future<void> write(String value) async {
    snapshot = value;
  }
}

class _FakeLocation extends FieldLocation {
  _FakeLocation() {
    updates = StreamController<FieldPosition>.broadcast(
      onListen: () => subscriptions++,
      onCancel: () => cancellations++,
    );
  }

  late final StreamController<FieldPosition> updates;
  int subscriptions = 0;
  int cancellations = 0;

  @override
  Stream<FieldPosition> watch() => updates.stream;
}

Future<void> _flush() => Future<void>.delayed(Duration.zero);

void main() {
  test('attendance starts location tracking after check-in and stops after check-out', () async {
    final location = _FakeLocation();
    final storage = _MemoryStorage();
    final data = FieldWorkData(location: location, storage: storage);
    addTearDown(location.updates.close);
    addTearDown(data.dispose);

    final selfie = Uint8List.fromList([1]);
    final fix = FieldPosition(17.42, 78.45, 15, DateTime.now());

    data.setForeground(true);
    await data.ready;
    expect(location.subscriptions, 0);
    await expectLater(
      data.recordAttendance(
        checkout: false,
        demoMatch: true,
        selfie: Uint8List(0),
        position: fix,
      ),
      throwsA(isA<FieldWorkException>()),
    );
    expect(data.active, isNull);

    await data.recordAttendance(
      checkout: false,
      demoMatch: true,
      selfie: selfie,
      position: fix,
    );
    expect(data.active!.checkIn, fix);
    expect(location.subscriptions, 1);
    location.updates.add(fix);
    await _flush();
    expect(data.livePosition, fix);

    data.setForeground(false);
    expect(location.cancellations, 1);
    expect(data.livePosition, isNull);
    data.setForeground(true);
    await _flush();
    expect(location.subscriptions, 2);

    await expectLater(
      data.recordAttendance(
        checkout: false,
        demoMatch: true,
        selfie: selfie,
        position: fix,
      ),
      throwsA(isA<FieldWorkException>()),
    );
    await data.recordAttendance(
      checkout: true,
      demoMatch: true,
      selfie: selfie,
      position: fix,
    );
    expect(location.cancellations, 2);
    expect(data.active, isNull);

    final restored = FieldWorkData(storage: storage);
    addTearDown(restored.dispose);
    await restored.ready;
    expect(restored.shifts.single.checkOut!.coordinates, fix.coordinates);
    expect(restored.shifts.single.isOpen, isFalse);
  });

  test('field visits require a fresh fix and retain record details across sessions', () async {
    final storage = _MemoryStorage();
    final data = FieldWorkData(storage: storage);
    addTearDown(data.dispose);
    final selfie = Uint8List.fromList([1]);
    final now = DateTime.now();

    await expectLater(
      data.recordVisit(
        outlet: 'Retailer',
        type: 'Follow-up',
        details: 'Payment discussion',
        selfie: selfie,
        position: FieldPosition(
          17.42,
          78.45,
          15,
          now.subtract(const Duration(minutes: 3)),
        ),
      ),
      throwsA(isA<FieldWorkException>()),
    );
    expect(data.visits, isEmpty);

    await data.recordVisit(
      outlet: 'Retailer',
      type: 'Follow-up',
      details: 'Payment discussion',
      selfie: selfie,
      position: FieldPosition(17.42, 78.45, 15, now),
    );
    expect(data.visits.single.selfie, selfie);

    final restored = FieldWorkData(storage: storage);
    addTearDown(restored.dispose);
    await restored.ready;
    expect(restored.visits.single.details, 'Payment discussion');
    expect(restored.visits.single.selfie, isNull);
  });
}
