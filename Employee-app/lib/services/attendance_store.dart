
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../models/attendance.dart';
import '../models/geo_tag.dart';
import 'employee_service.dart';
import 'mock_data.dart';

class AttendanceStore {
  AttendanceStore._();

  static final instance = AttendanceStore._();

  final ValueNotifier<AttendanceDay?> today = ValueNotifier(null);

  /// Restore today's attendance from the backend.
  Future<void> refreshToday() async {
    final records = await EmployeeService.getAttendanceHistory();
    final now = DateTime.now();

    Map<String, dynamic>? todayRecord;

    for (final item in records) {
      final record = Map<String, dynamic>.from(item);
      final date = DateTime.parse(
        record['attendance_date'] as String,
      );

      if (date.year == now.year &&
          date.month == now.month &&
          date.day == now.day) {
        todayRecord = record;
        break;
      }
    }

    if (todayRecord == null) {
      today.value = null;
      return;
    }

    DateTime? parseTime(String key) {
      final value = todayRecord![key];
      if (value == null) return null;
      return DateTime.parse(value as String).toLocal();
    }

    final checkIn = parseTime('check_in');
    final approved = todayRecord['is_approved'] == true;

    today.value = AttendanceDay(
      date: DateTime.parse(
        todayRecord['attendance_date'] as String,
      ),
      status: AttendanceStatus.present,
      checkIn: checkIn,
      checkOut: parseTime('check_out'),
      details: approved ? 'Approved' : 'Pending approval',
    );
  }

  /// Retain the captured selfie and GPS details in the current session.
  void checkIn({
    required Uint8List selfie,
    required GeoTag geo,
  }) {
    final now = DateTime.now();
    final minutes = now.hour * 60 + now.minute;

    today.value = AttendanceDay(
      date: now,
      status: minutes > MockData.shiftStartMinutes
          ? AttendanceStatus.late
          : AttendanceStatus.present,
      checkIn: now,
      details: 'GPS verified',
      selfie: selfie,
      geo: geo,
    );
  }

  /// Local fallback update. Backend check-out should be called first.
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

  AttendanceMonth get currentMonth {
    final now = DateTime.now();
    final day = today.value;

    return AttendanceMonth(
      month: DateTime(now.year, now.month),
      totals: {if (day != null) day.status: 1},
      days: [?day],
    );
  }
}
