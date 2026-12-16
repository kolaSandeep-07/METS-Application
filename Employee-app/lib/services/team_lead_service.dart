import 'api_client.dart';

class TeamLeadService {
  static Future<List<Map<String, dynamic>>> getEmployees() async {
    final response = await ApiClient.get('/team-leads/me/employees');
    return _list(response);
  }

  static Future<List<Map<String, dynamic>>> getAttendance({
    DateTime? date,
  }) async {
    final query = date == null
        ? ''
        : '?attendance_date=${_dateString(date)}';

    final response = await ApiClient.get('/team-leads/attendance$query');
    return _list(response);
  }

  static Future<Map<String, dynamic>> getAttendanceSummary() async {
    final response =
        await ApiClient.get('/team-leads/attendance-summary');

    return Map<String, dynamic>.from(response as Map);
  }

  static Future<List<Map<String, dynamic>>> getEmployeeAttendanceHistory(
    int employeeId, {
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final params = <String>[];

    if (startDate != null) {
      params.add('start_date=${_dateString(startDate)}');
    }

    if (endDate != null) {
      params.add('end_date=${_dateString(endDate)}');
    }

    final query = params.isEmpty ? '' : '?${params.join('&')}';

    final response = await ApiClient.get(
      '/team-leads/employees/$employeeId/attendance-history$query',
    );

    return _list(response);
  }

static Future<Map<String, dynamic>> reviewAttendance({
    required int attendanceId,
    required String decision,
    String? reason,
    }) async {
    if (decision != 'approved' && decision != 'rejected') {
        throw ArgumentError('Decision must be approved or rejected');
    }

    if (decision == 'rejected' &&
        (reason == null || reason.trim().isEmpty)) {
        throw ArgumentError('A reason is required when rejecting attendance');
    }

    final body = <String, dynamic>{
        'decision': decision,
        if (decision == 'rejected') 'reason': reason!.trim(),
    };

    final response = await ApiClient.patch(
        '/team-leads/attendance/$attendanceId/review',
        body: body,
    );

    return Map<String, dynamic>.from(response as Map);
    }

  static List<Map<String, dynamic>> _list(dynamic response) {
    if (response is! List) {
      throw const FormatException('Expected a list from the server');
    }

    return response
        .map((item) => Map<String, dynamic>.from(item as Map))
        .toList();
  }

  static String _dateString(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }
}
