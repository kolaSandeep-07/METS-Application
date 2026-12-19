import 'package:material_ui/material_ui.dart';

import 'api_service.dart';

enum Attendance { present, late, leave, absent }

enum VisitStatus { pending, approved, correction, rejected, escalated }

extension AttendanceLabel on Attendance {
  String get label => name[0].toUpperCase() + name.substring(1);
  bool get onDuty => this == Attendance.present || this == Attendance.late;
}

extension VisitStatusLabel on VisitStatus {
  String get label => name[0].toUpperCase() + name.substring(1);
}

class Employee {
  const Employee({
    required this.id,
    required this.name,
    required this.attendance,
    required this.performance,
    required this.visits,
    this.checkIn,
    this.area,
    this.updated,
    this.userId,
    this.profileId,
    this.email,
  });
  final String id, name;
  final Attendance attendance;
  final int performance, visits;
  final String? checkIn, area, updated, email;
  final int? userId, profileId;
  String get initials =>
      name.split(' ').map((part) => part.isEmpty ? '' : part[0]).join();
  String get firstName => name.split(' ').first;
  String get summary => switch (attendance) {
    Attendance.present ||
    Attendance.late => 'In ${checkIn ?? '—'} · $visits visits recorded',
    Attendance.leave => 'Leave status is not supplied by the attendance API',
    Attendance.absent => 'No check-in recorded today',
  };
}

class Evidence {
  const Evidence(this.label, this.time, this.icon, this.color);
  final String label, time;
  final IconData icon;
  final Color color;
}

class VisitDecision {
  const VisitDecision(this.status, this.time, {this.reason, this.notes});
  final VisitStatus status;
  final DateTime time;
  final String? reason, notes;
}

class Visit {
  Visit({
    required this.id,
    required this.outlet,
    required this.employee,
    required this.area,
    required this.start,
    required this.submitted,
    required this.photos,
    required this.description,
    this.summary = 'Field visit',
    this.coordinates = 'Location details are not available from this endpoint',
    this.distance = 'Not available',
    this.mismatch = false,
    this.decision,
  });
  final String id, outlet, area, start, submitted, description, summary;
  final String coordinates, distance;
  final Employee employee;
  final bool mismatch;
  final List<Evidence> photos;
  VisitDecision? decision;
  VisitStatus get status => decision?.status ?? VisitStatus.pending;
  String get fullOutlet => outlet;
  bool get needsAttention => mismatch && status == VisitStatus.pending;
}

class FieldForceData extends ChangeNotifier {
  List<Employee> employees = [];
  List<Visit> visits = [];
  bool loading = false;
  String? loadError;
  String leadName = 'Team Lead';
  Map<String, dynamic>? attendanceSummary;
  List<Map<String, dynamic>> attendanceRecords = [];
  List<Map<String, dynamic>> leaveRecords = [];
  List<Map<String, dynamic>> performanceRecords = [];

  Future<void> load() async {
    loading = true;
    loadError = null;
    notifyListeners();
    try {
      final results = await Future.wait([
        TeamLeadApiService.instance.getMe(),
        TeamLeadApiService.instance.getTeamEmployees(),
        TeamLeadApiService.instance.getVisitHistory(),
        TeamLeadApiService.instance.getTeamAttendance(),
        TeamLeadApiService.instance.getAttendanceSummary(),
        TeamLeadApiService.instance.getTeamPerformance(),
        TeamLeadApiService.instance.getTeamLeaveRequests(),
      ]);
      final me = results[0] as Map<String, dynamic>;
      leadName = me['full_name']?.toString() ?? 'Team Lead';
      final employeeRows = results[1] as List<Map<String, dynamic>>;
      final visitRows = results[2] as List<Map<String, dynamic>>;
      attendanceRecords = results[3] as List<Map<String, dynamic>>;
      attendanceSummary = results[4] as Map<String, dynamic>;
      performanceRecords = results[5] as List<Map<String, dynamic>>;
      leaveRecords = results[6] as List<Map<String, dynamic>>;

      final today = DateTime.now();
      final todayRecords = attendanceRecords.where((row) {
        final raw = row['attendance_date']?.toString();
        return raw != null &&
            raw.startsWith(
              '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}',
            );
      }).toList();

      employees = employeeRows.map((row) {
        final profileId = _int(row['id']);
        final userId = _int(row['user_id']);
        final attendance = todayRecords
            .where((r) => _int(r['employee_id']) == profileId)
            .firstOrNull;
        final checkIn = attendance?['check_in']?.toString();
        final checkInTime = checkIn == null
            ? null
            : DateTime.tryParse(checkIn)?.toLocal();
        final dateKey =
            '${today.year.toString().padLeft(4, '0')}-${today.month.toString().padLeft(2, '0')}-${today.day.toString().padLeft(2, '0')}';
        final onApprovedLeave = leaveRecords.any(
          (leave) =>
              _int(leave['employee_id']) == profileId &&
              leave['status'] == 'approved' &&
              (DateTime.tryParse(leave['start_date']?.toString() ?? '')
                          ?.compareTo(DateTime.parse(dateKey)) ??
                      1) <=
                  0 &&
              (DateTime.tryParse(leave['end_date']?.toString() ?? '')
                          ?.compareTo(DateTime.parse(dateKey)) ??
                      -1) >=
                  0,
        );
        final status = checkIn != null
            ? Attendance.present
            : onApprovedLeave
            ? Attendance.leave
            : Attendance.absent;
        final perf = performanceRecords
            .where((r) => _int(r['employee_user_id']) == userId)
            .firstOrNull;
        final perfItems =
            (perf?['performance'] as List?)
                ?.whereType<Map<String, dynamic>>()
                .toList() ??
            [];
        final visitMetric = perfItems
            .where(
              (p) =>
                  p['metric'] == 'visits' && p['calculation_available'] == true,
            )
            .firstOrNull;
        final percentage = visitMetric == null
            ? 0
            : (_num(visitMetric['achievement_percentage'])?.round() ?? 0);
        final visitsCount = visitRows
            .where((v) => _int(v['employee_user_id']) == userId)
            .length;
        return Employee(
          id: row['employee_code']?.toString() ?? profileId.toString(),
          name: row['full_name']?.toString() ?? 'Employee',
          attendance: status,
          performance: percentage,
          checkIn: checkInTime == null ? null : _time(checkInTime),
          area: row['territory']?.toString(),
          visits: visitsCount,
          userId: userId,
          profileId: profileId,
          email: row['email']?.toString(),
        );
      }).toList();

      final byUser = {for (final e in employees) e.userId: e};
      visits = visitRows
          .map((row) {
            final employee = byUser[_int(row['employee_user_id'])];
            if (employee == null) return null;
            final status = _visitStatus(row['status']?.toString());
            final submittedAt = DateTime.tryParse(
              row['submitted_at']?.toString() ?? '',
            );
            final visitDate = row['visit_date']?.toString() ?? '';
            final party =
                row['customer_name']?.toString() ??
                row['retailer_name']?.toString() ??
                'Visit #${row['id']}';
            final evidenceCount = _int(row['evidence_count']) ?? 0;
            return Visit(
              id: row['id'].toString(),
              outlet: party,
              employee: employee,
              area: employee.area ?? '',
              start: _dateTimeLabel(submittedAt) ?? visitDate,
              submitted: _dateTimeLabel(submittedAt) ?? 'Not submitted',
              photos: List.generate(
                evidenceCount,
                (i) => Evidence(
                  'Evidence ${i + 1}',
                  'Uploaded evidence',
                  Icons.photo_outlined,
                  const Color(0xFF303952),
                ),
              ),
              description:
                  row['purpose']?.toString() ??
                  row['notes']?.toString() ??
                  'No visit notes supplied.',
              summary: row['purpose']?.toString() ?? 'Field visit',
              decision: status == VisitStatus.pending
                  ? null
                  : VisitDecision(
                      status,
                      submittedAt ??
                          DateTime.tryParse(visitDate) ??
                          DateTime.now(),
                      reason: row['rejection_reason']?.toString(),
                    ),
            );
          })
          .whereType<Visit>()
          .toList();
    } on Object catch (error) {
      loadError = error.toString();
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  int count(VisitStatus status, {Employee? employee}) => visits
      .where(
        (v) =>
            v.status == status &&
            (employee == null || v.employee.id == employee.id),
      )
      .length;
  int attendanceCount(Attendance status) =>
      employees.where((e) => e.attendance == status).length;
  int get visitsInHistory => visits.length;
  int get averageAchievementPercent {
    final values = performanceRecords
        .expand(
          (e) => (e['performance'] as List? ?? const [])
              .whereType<Map<String, dynamic>>(),
        )
        .where((p) => p['calculation_available'] == true)
        .map((p) => _num(p['achievement_percentage']))
        .whereType<double>()
        .toList();
    return values.isEmpty
        ? 0
        : (values.reduce((a, b) => a + b) / values.length).round();
  }

  Future<bool> decide(
    Visit visit,
    VisitStatus status, {
    String? reason,
    String? notes,
  }) async {
    final id = int.tryParse(visit.id);
    if (id == null ||
        visit.status != VisitStatus.pending ||
        status == VisitStatus.pending) {
      return false;
    }
    try {
      if (status == VisitStatus.approved) {
        await TeamLeadApiService.instance.approveVisit(id);
      } else if (status == VisitStatus.correction) {
        await TeamLeadApiService.instance.requestCorrection(
          id,
          [
            reason,
            notes,
          ].whereType<String>().where((v) => v.trim().isNotEmpty).join(': '),
        );
      } else if (status == VisitStatus.rejected) {
        await TeamLeadApiService.instance.rejectVisit(
          id,
          [
            reason,
            notes,
          ].whereType<String>().where((v) => v.trim().isNotEmpty).join(': '),
        );
      } else {
        return false;
      }
      await load();
      return true;
    } on Object catch (error) {
      loadError = error.toString();
      notifyListeners();
      return false;
    }
  }

  static int? _int(dynamic value) =>
      value is num ? value.toInt() : int.tryParse(value?.toString() ?? '');
  static double? _num(dynamic value) => value is num
      ? value.toDouble()
      : double.tryParse(value?.toString() ?? '');
  static String _time(DateTime value) {
    final hour = value.hour % 12 == 0 ? 12 : value.hour % 12;
    return '$hour:${value.minute.toString().padLeft(2, '0')} ${value.hour >= 12 ? 'PM' : 'AM'}';
  }

  static String? _dateTimeLabel(DateTime? value) =>
      value == null ? null : _time(value.toLocal());
  static VisitStatus _visitStatus(String? value) => switch (value) {
    'approved' => VisitStatus.approved,
    'rejected' => VisitStatus.rejected,
    'correction_requested' => VisitStatus.correction,
    'escalated' => VisitStatus.escalated,
    _ => VisitStatus.pending,
  };
}
