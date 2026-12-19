import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'api_service.dart';
import 'reviews.dart';
import 'ui.dart';

String _todayLabel() {
  final now = DateTime.now();
  const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
  return '${weekdays[now.weekday - 1]}, ${now.day} ${months[now.month - 1]}';
}

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.data,
    required this.onReviews,
    required this.onMap,
    required this.onTargets,
    required this.onPayroll,
  });
  final FieldForceData data;
  final VoidCallback onReviews, onMap, onTargets, onPayroll;

  @override
  Widget build(BuildContext context) {
    if (data.loading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (data.loadError != null) {
      return PageList(
        children: [
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title('Unable to load Team Lead data', size: 16),
                const SizedBox(height: 7),
                Caption(data.loadError!),
                const SizedBox(height: 12),
                primary('Retry', data.load),
              ],
            ),
          ),
        ],
      );
    }
    final pending = data.count(VisitStatus.pending);
    final flagged = data.visits
        .where((visit) => visit.needsAttention)
        .firstOrNull;
    return PageList(
      padding: EdgeInsets.zero,
      children: [
        Stack(
          children: [
            Container(height: 151, width: double.infinity, color: blue),
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(19, 22, 19, 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Caption('Good afternoon', color: textMain),
                            title(data.leadName, size: 23),
                            const SizedBox(height: 3),
                            const Caption(
                              'Team Lead · Assigned team',
                              color: textMain,
                            ),
                          ],
                        ),
                      ),
                      Initials(data.leadName.split(' ').where((part) => part.isNotEmpty).map((part) => part[0]).take(2).join(), size: 46, color: const Color(0xFF1B284D)),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Panel(
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: title('Today · ${_todayLabel()}', size: 14),
                            ),
                            StatusPill(
                              '${data.employees.length} in team',
                              muted,
                              line,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        AttendanceCounts(
                          Attendance.values.map(data.attendanceCount).toList(),
                        ),
                        const SizedBox(height: 12),
                        primary(
                          pending == 0
                              ? 'Open visit reviews'
                              : 'Review $pending pending visits',
                          onReviews,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title('Team Lead attendance', size: 14),
                const SizedBox(height: 6),
                const Caption('Personal Team Lead check-in and check-out are not connected to a backend endpoint yet. Employee attendance records below are loaded from the server.'),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Expanded(
                child: Panel(
                  onTap: onReviews,
                  child: _HomeMetric(
                    label: 'Visits in history',
                    value: '${data.visitsInHistory}',
                    suffix: 'in team history',
                    fraction: data.visitsInHistory == 0 ? 0 : 1,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Panel(
                  onTap: onTargets,
                  child: _HomeMetric(
                    label: 'Average target achievement',
                    value: '${data.averageAchievementPercent}%',
                    fraction: data.averageAchievementPercent / 100,
                  ),
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 14),
          child: Row(
            children: [
              Expanded(
                child: _Shortcut(
                  Icons.fact_check_outlined,
                  'Reviews',
                  onReviews,
                ),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _Shortcut(Icons.location_on_outlined, 'Team map', onMap),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _Shortcut(Icons.track_changes, 'Targets', onTargets),
              ),
              const SizedBox(width: 7),
              Expanded(
                child: _Shortcut(
                  Icons.receipt_long_outlined,
                  'Payroll',
                  onPayroll,
                ),
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title('Needs your attention'),
              const SizedBox(height: 9),
              if (flagged != null) ...[
                Panel(
                  onTap: () async {
                    final reviewed = await openVisit(context, data, flagged);
                    if (context.mounted && reviewed == true) onReviews();
                  },
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      title(flagged.fullOutlet, size: 14),
                      const SizedBox(height: 5),
                      StatusPill.mismatch,
                      const SizedBox(height: 5),
                      Caption(
                        '${flagged.employee.name} · photo taken 1.8 km from the outlet',
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 9),
              ],

            ],
          ),
        ),
      ],
    );
  }
}

class _HomeMetric extends StatelessWidget {
  const _HomeMetric({
    required this.label,
    required this.value,
    required this.fraction,
    this.suffix,
  });
  final String label, value;
  final String? suffix;
  final double fraction;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Caption(label),
      const SizedBox(height: 4),
      Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: 4,
        children: [
          title(value, size: 22),
          if (suffix != null) Caption(suffix!),
        ],
      ),
      const SizedBox(height: 6),
      LinearProgressIndicator(
        value: fraction,
        minHeight: 6,
        color: orange,
        backgroundColor: line,
        borderRadius: BorderRadius.circular(7),
      ),
    ],
  );
}

class _Shortcut extends StatelessWidget {
  const _Shortcut(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) => Panel(
    onTap: onTap,
    padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 3),
    child: Column(
      children: [
        Icon(icon, size: 20, color: lightBlue),
        const SizedBox(height: 4),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
        ),
      ],
    ),
  );
}

class TeamPage extends StatefulWidget {
  const TeamPage({
    super.key,
    required this.data,
    required this.onMap,
    required this.onEmployee,
  });
  final FieldForceData data;
  final VoidCallback onMap;
  final ValueChanged<Employee> onEmployee;
  @override
  State<TeamPage> createState() => _TeamPageState();
}

class _TeamPageState extends State<TeamPage> {
  static const _filters = ['All', 'Present', 'Late', 'Not in'];
  int _filter = 0;

  Future<void> _reviewAttendance(
    BuildContext context,
    Map<String, dynamic> record,
    String decision,
  ) async {
    String? reason;
    if (decision == 'rejected') {
      final controller = TextEditingController();
      reason = await showDialog<String>(
        context: context,
        builder: (dialogContext) => AlertDialog(
          title: const Text('Reject attendance'),
          content: TextField(
            controller: controller,
            maxLength: 500,
            minLines: 2,
            maxLines: 4,
            decoration: const InputDecoration(
              labelText: 'Reason',
              hintText: 'Explain why this attendance is rejected',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                final value = controller.text.trim();
                if (value.isNotEmpty) Navigator.pop(dialogContext, value);
              },
              child: const Text('Reject'),
            ),
          ],
        ),
      );
      controller.dispose();
      if (reason?.trim().isEmpty ?? true) return;
    }
    final attendanceId = int.tryParse(
      record['attendance_id']?.toString() ?? record['id']?.toString() ?? '',
    );
    if (attendanceId == null) return;
    try {
      await TeamLeadApiService.instance.reviewAttendance(
        attendanceId,
        decision,
        reason: reason,
      );
      await widget.data.load();
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Attendance $decision successfully.')),
      );
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Attendance review failed: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final members = data.employees.where(
      (employee) => switch (_filter) {
        1 => employee.attendance == Attendance.present,
        2 => employee.attendance == Attendance.late,
        3 => !employee.attendance.onDuty,
        _ => true,
      },
    );
    return Column(
      children: [
        ColoredBox(
          color: surface,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 14, 9),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: title('My team', size: 24)),
                    OutlinedButton(
                      onPressed: widget.onMap,
                      child: const Text('Map'),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 7,
                  children: [
                    for (int i = 0; i < _filters.length; i++)
                      ChoiceChip(
                        showCheckmark: false,
                        label: Text(_filters[i]),
                        selected: i == _filter,
                        selectedColor: blue,
                        onSelected: (_) => setState(() => _filter = i),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
        Expanded(
          child: PageList(
            children: [
              AttendanceCounts(
                Attendance.values.map(data.attendanceCount).toList(),
              ),
              final pendingAttendance = data.attendanceRecords
                  .where((record) => record['approval_status'] == 'pending')
                  .toList();
              if (pendingAttendance.isNotEmpty) ...[
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      title('Pending attendance approvals', size: 15),
                      const SizedBox(height: 8),
                      for (final record in pendingAttendance) ...[
                        Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  title(record['employee_name']?.toString() ?? 'Employee', size: 13),
                                  Caption('${record['attendance_date'] ?? '—'} · Check-in ${record['check_in'] ?? '—'}'),
                                ],
                              ),
                            ),
                            TextButton(
                              onPressed: () => _reviewAttendance(context, record, 'approved'),
                              child: const Text('Approve'),
                            ),
                            TextButton(
                              onPressed: () => _reviewAttendance(context, record, 'rejected'),
                              child: const Text('Reject'),
                            ),
                          ],
                        ),
                        if (record != pendingAttendance.last) const Divider(height: 12),
                      ],
                    ],
                  ),
                ),
              ],
              for (final employee in members)
                EmployeeTile(
                  employee: employee,
                  subtitle: employee.summary,
                  trailing: StatusPill.attendance(employee.attendance),
                  onTap: () => widget.onEmployee(employee),
                ),
              const Note('You can see only the employees assigned to you.'),
            ],
          ),
        ),
      ],
    );
  }
}

class EmployeeTile extends StatelessWidget {
  const EmployeeTile({
    super.key,
    required this.employee,
    required this.subtitle,
    required this.trailing,
    required this.onTap,
  });
  final Employee employee;
  final String subtitle;
  final Widget trailing;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Panel(
    onTap: onTap,
    child: Row(
      children: [
        Initials(employee.initials),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              title(employee.name, size: 14),
              const SizedBox(height: 3),
              Caption(subtitle),
            ],
          ),
        ),
        const SizedBox(width: 8),
        trailing,
      ],
    ),
  );
}

class TeamMapPage extends StatelessWidget {
  const TeamMapPage({super.key, required this.data});
  final FieldForceData data;

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: pageBar('Team map'),
    body: const PageList(
      children: [
        Panel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(Icons.location_disabled_outlined, size: 34, color: muted),
              SizedBox(height: 10),
              Text('Live team locations are unavailable', style: TextStyle(fontWeight: FontWeight.w700)),
              SizedBox(height: 6),
              Caption('The current Team Lead API provides attendance coordinates but does not provide a live location feed or map endpoint. No sample pins are shown.'),
            ],
          ),
        ),
      ],
    ),
  );
}

class EmployeePage extends StatelessWidget {
  const EmployeePage({super.key, required this.data, required this.employee});
  final FieldForceData data;
  final Employee employee;

  @override
  Widget build(BuildContext context) {
    final visits = data.visits.where((visit) => visit.employee.id == employee.id);
    final pending = data.count(VisitStatus.pending, employee: employee);
    final attendance = data.attendanceRecords.where((row) => row['employee_id'] == employee.profileId).firstOrNull;
    return Scaffold(
      appBar: pageBar(
        employee.name,
        trailing: StatusPill.attendance(employee.attendance),
      ),
      body: PageList(
        children: [
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Initials(employee.initials),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          title('Market Executive', size: 14),
                          Caption('${employee.id} · ${employee.area ?? 'Territory not assigned'}'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                TextRow(
                  'Checked in',
                  employee.checkIn == null ? employee.summary : '${employee.checkIn} · check-in recorded',
                ),
                TextRow(
                  'Territory',
                  employee.area ?? 'Not provided',
                  divider: true,
                ),
              ],
            ),
          ),

          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: title("Visit history", size: 14)),
                    Caption('${employee.visits} visits in returned history'),
                  ],
                ),
                if (visits.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Caption('No visit records on this screen.'),
                  ),
                for (final visit in visits)
                  InkWell(
                    onTap: () async {
                      final reviewed = await openVisit(context, data, visit);
                      if (context.mounted && reviewed == true)
                        Navigator.of(context).pop(true);
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  visit.outlet,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                Caption('${visit.start} · ${visit.area}'),
                              ],
                            ),
                          ),
                          StatusPill.visit(visit.status),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title('Visit performance', size: 14),
                Text('${employee.performance}% achievement on calculated visit targets'),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: (employee.performance / 100).clamp(0.0, 1.0).toDouble()),
              ],
            ),
          ),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title('Latest attendance record', size: 14),
                if (attendance == null)
                  const Caption('No attendance record was returned for today.')
                else ...[
                  TextRow('Date', attendance['attendance_date']?.toString() ?? '—'),
                  TextRow('Check-in', attendance['check_in']?.toString() ?? '—', divider: true),
                  TextRow('Check-out', attendance['check_out']?.toString() ?? 'Not checked out', divider: true),
                  TextRow('Approval', attendance['approval_status']?.toString() ?? 'Pending', divider: true),
                ],
              ],
            ),
          ),
        ],
      ),
      bottomNavigationBar: ActionBar(
        child: primary(
          pending == 0 ? 'Open employee reviews' : 'Review pending visits',
          () => Navigator.of(context).pop(true),
        ),
      ),
    );
  }
}

class ProfilePage extends StatelessWidget {
  const ProfilePage({
    super.key,
    required this.data,
    required this.onTeam,
    required this.onMonthly,
    required this.onAttendance,
    required this.onEmployeeAttendance,
    required this.onLogout,
  });
  final FieldForceData data;
  final VoidCallback onTeam,
      onMonthly,
      onAttendance,
      onEmployeeAttendance,
      onLogout;
  @override
  Widget build(BuildContext context) => PageList(
    padding: EdgeInsets.zero,
    children: [
      Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 26),
        color: surface,
        child: Column(
          children: [
            Initials(data.leadName.split(' ').where((part) => part.isNotEmpty).map((part) => part[0]).take(2).join(), size: 68, color: blue),
            const SizedBox(height: 10),
            title(data.leadName, size: 22),
            const SizedBox(height: 5),
            const Caption('Team Lead · Signed in'),
          ],
        ),
      ),
      Padding(
        padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
        child: Column(
          children: [
            Panel(
              child: Column(
                children: [
                  TextRow('Assigned employees', '${data.employees.length}'),
                  TextRow('Pending visit reviews', '${data.count(VisitStatus.pending)}', divider: true),
                ],
              ),
            ),
            const SizedBox(height: 11),
            const Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'Your access',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      StatusPill('Team Lead', lightBlue, Color(0xFF293352)),
                    ],
                  ),
                  SizedBox(height: 7),
                  Caption(
                    'Visits, attendance, targets and on-duty location of your assigned team only.',
                  ),
                ],
              ),
            ),
            const SizedBox(height: 11),
            Panel(
              padding: EdgeInsets.zero,
              child: Column(
                children: [
                  ListTile(
                    title: const Text('My team'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: onTeam,
                  ),
                  const Divider(height: 1, color: line),
                  ListTile(
                    title: const Text('Monthly performance'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: onMonthly,
                  ),
                  const Divider(height: 1, color: line),
                  ListTile(
                    title: const Text('My attendance report'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: onAttendance,
                  ),
                  const Divider(height: 1, color: line),
                  ListTile(
                    title: const Text('Employee attendance history'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: onEmployeeAttendance,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 11),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  foregroundColor: salmon,
                  side: const BorderSide(color: Color(0xFF744535)),
                ),
                onPressed: () async {
                  final confirmed = await showDialog<bool>(
                    context: context,
                    builder: (dialog) => AlertDialog(
                      title: const Text('Log out?'),
                      content: const Text(
                        'You will return to the FieldForce sign-in screen.',
                      ),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(dialog, false),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () => Navigator.pop(dialog, true),
                          child: const Text('Log out'),
                        ),
                      ],
                    ),
                  );
                  if (context.mounted && confirmed == true) onLogout();
                },
                child: const Text('Log out'),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
