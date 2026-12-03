import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../models/attendance.dart';
import '../models/geo_tag.dart';
import 'mock_data.dart';

/// Shared attendance data, same idea as VisitStore: Home and the Attendance
/// tab both listen to [today], so they always show the same thing.
///
/// Backend later: checkIn() and checkOut() would POST to the FastAPI server.
class AttendanceStore {
  AttendanceStore._();

  static final instance = AttendanceStore._();

  /// Today's record. null = not checked in yet.
  final ValueNotifier<AttendanceDay?> today = ValueNotifier(null);

  void checkIn({required Uint8List selfie, required GeoTag geo}) {
    final now = DateTime.now();
    final minutes = now.hour * 60 + now.minute;
    today.value = AttendanceDay(
      date: now,
      // Simple rule for the prototype. The backend should decide this,
      // because HR may allow a few minutes of grace time.
      status: minutes > MockData.shiftStartMinutes
          ? AttendanceStatus.late
          : AttendanceStatus.present,
      checkIn: now,
      details: 'GPS verified',
      selfie: selfie,
      geo: geo,
    );
  }

  void checkOut() {
    final day = today.value;
    if (day == null || day.checkOut != null) return;
    today.value = AttendanceDay(
      date: day.date,
      status: day.status,
      checkIn: day.checkIn,
      checkOut: DateTime.now(),
      details: day.details,
      selfie: day.selfie,
      geo: day.geo,
    );
  }

  /// This month, containing only today's record until the backend exists.
  AttendanceMonth get currentMonth {
    final now = DateTime.now();
    final day = today.value;
    return AttendanceMonth(
      month: DateTime(now.year, now.month),
      totals: {if (day != null) day.status: 1},
      days: [?day], // "?day" = include it only when it isn't null
    );
  }
}
