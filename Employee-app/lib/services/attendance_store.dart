import 'package:material_ui/material_ui.dart';

import '../models/attendance.dart';
import 'api_service.dart';

class AttendanceStore extends ChangeNotifier {
  AttendanceStore._();
  static final instance = AttendanceStore._();

  final ValueNotifier<AttendanceDay?> today = ValueNotifier(null);
  List<AttendanceDay> _history = [];
  bool isLoading = false;
  String? error;
  bool _loaded = false;

  List<AttendanceDay> get history => List.unmodifiable(_history);

  Future<void> loadHistory({bool forceRefresh = false, String? month}) async {
    if (isLoading || (_loaded && !forceRefresh && month == null)) return;
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      final rows = await ApiService.instance.getAttendanceHistory(month: month);
      _history = rows.map(_fromApi).toList()
        ..sort((a, b) => b.date.compareTo(a.date));
      final now = DateTime.now();
      AttendanceDay? todayRecord;
      for (final day in _history) {
        if (day.date.year == now.year &&
            day.date.month == now.month &&
            day.date.day == now.day) {
          todayRecord = day;
          break;
        }
      }
      today.value = todayRecord;
      _loaded = true;
    } catch (e) {
      error = e.toString();
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  AttendanceDay _fromApi(Map<String, dynamic> json) {
    DateTime? parse(String key) {
      final value = json[key]?.toString();
      return value == null ? null : DateTime.tryParse(value)?.toLocal();
    }

    final dateValue =
        DateTime.tryParse(json['attendance_date']?.toString() ?? '') ??
        DateTime.now();
    final checkIn = parse('check_in');
    final checkOut = parse('check_out');
    return AttendanceDay(
      date: dateValue,
      status: checkIn == null
          ? AttendanceStatus.absent
          : AttendanceStatus.present,
      checkIn: checkIn,
      checkOut: checkOut,
      details: json['is_approved'] == true ? 'Approved' : 'Pending approval',
    );
  }

  AttendanceMonth get currentMonth {
    final now = DateTime.now();
    final days = _history
        .where((d) => d.date.year == now.year && d.date.month == now.month)
        .toList();
    final totals = <AttendanceStatus, int>{};
    for (final day in days) {
      totals[day.status] = (totals[day.status] ?? 0) + 1;
    }
    return AttendanceMonth(
      month: DateTime(now.year, now.month),
      totals: totals,
      days: days,
    );
  }

  AttendanceMonth monthFor(DateTime month) {
    final days = _history
        .where((d) => d.date.year == month.year && d.date.month == month.month)
        .toList();
    final totals = <AttendanceStatus, int>{};
    for (final day in days) {
      totals[day.status] = (totals[day.status] ?? 0) + 1;
    }
    return AttendanceMonth(
      month: DateTime(month.year, month.month),
      totals: totals,
      days: days,
    );
  }

  void clear() {
    _history = [];
    _loaded = false;
    error = null;
    today.value = null;
    notifyListeners();
  }
}
