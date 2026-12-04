import 'dart:typed_data';

import 'geo_tag.dart';

enum AttendanceStatus {
  present('Present'),
  late('Late'),
  leave('Leave'),
  absent('Absent');

  const AttendanceStatus(this.label);

  final String label;
}

/// One row of the daily log.
class AttendanceDay {
  const AttendanceDay({
    required this.date,
    required this.status,
    this.checkIn,
    this.checkOut,
    this.details = '',
    this.selfie,
    this.geo,
  });

  final DateTime date;
  final AttendanceStatus status;
  final DateTime? checkIn; // null on leave / absent days
  final DateTime? checkOut; // null while still working
  final String details; // "6 visits · GPS verified", "No check-in recorded"
  final Uint8List? selfie; // check-in photo, to be uploaded to the backend
  final GeoTag? geo; // where the employee checked in

  /// Time worked. null until the employee has checked out.
  Duration? get worked => checkIn == null || checkOut == null
      ? null
      : checkOut!.difference(checkIn!);

  /// Key names are a guess: confirm them with the backend team.
  /// FastAPI sends dates as text like "2026-11-30T09:22:00Z".
  factory AttendanceDay.fromJson(Map<String, dynamic> json) {
    DateTime? time(String key) => json[key] == null
        ? null
        : DateTime.parse(json[key] as String).toLocal();

    return AttendanceDay(
      date: DateTime.parse(json['date'] as String),
      status: AttendanceStatus.values.byName(json['status'] as String),
      checkIn: time('check_in'),
      checkOut: time('check_out'),
      details: (json['details'] as String?) ?? '',
    );
  }
}

/// A month's totals plus its daily log.
class AttendanceMonth {
  const AttendanceMonth({
    required this.month,
    required this.totals,
    required this.days,
  });

  final DateTime month; // first day of the month
  final Map<AttendanceStatus, int> totals;
  final List<AttendanceDay> days; // newest first
}
