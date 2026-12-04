import 'package:material_ui/material_ui.dart';

import 'field_work.dart';
import 'field_work_data.dart';
import 'models.dart';
import 'reviews.dart';
import 'ui.dart';

class HomePage extends StatelessWidget {
  const HomePage({
    super.key,
    required this.data,
    required this.onReviews,
    required this.onMap,
    required this.onTargets,
    required this.onPayroll,
    required this.fieldWork,
  });
  final FieldForceData data;
  final FieldWorkData fieldWork;
  final VoidCallback onReviews, onMap, onTargets, onPayroll;

  @override
  Widget build(BuildContext context) {
    final pending = data.count(VisitStatus.pending);
    final unverified = data.employees.length - data.recommendations.length;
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
                            title('Priya Sharma', size: 23),
                            const SizedBox(height: 3),
                            const Caption(
                              'Team Lead · Hyderabad West',
                              color: textMain,
                            ),
                          ],
                        ),
                      ),
                      const Initials('PS', size: 46, color: Color(0xFF1B284D)),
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
                              child: title('Today · Wed, 2 Dec', size: 14),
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
          child: ListenableBuilder(
            listenable: fieldWork,
            builder: (context, _) => Panel(
              onTap: () =>
                  openPage<void>(context, FieldWorkPage(data: fieldWork)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: title('My field work', size: 14)),
                      if (!fieldWork.loading)
                        StatusPill(
                          fieldWork.active == null
                              ? 'Checked out'
                              : 'Checked in',
                          fieldWork.active == null ? muted : green,
                          fieldWork.active == null
                              ? line
                              : const Color(0xFF163629),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 5,
                    children: [
                      OutlinedButton.icon(
                        onPressed: fieldWork.loading
                            ? null
                            : () => openAttendanceEvidence(
                                context,
                                fieldWork,
                                checkout: fieldWork.active != null,
                              ),
                        icon: const Icon(Icons.schedule, size: 16),
                        label: Text(
                          fieldWork.loading
                              ? 'Attendance'
                              : fieldWork.active == null
                              ? 'Check in'
                              : 'Check out',
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () => openPage<void>(
                          context,
                          FieldWorkPage(data: fieldWork, openVisits: true),
                        ),
                        icon: const Icon(Icons.pin_drop_outlined, size: 16),
                        label: const Text('My visits'),
                      ),
                      TextButton(
                        onPressed: () => openPage<void>(
                          context,
                          FieldWorkPage(data: fieldWork),
                        ),
                        child: const Text('Attendance & GPS'),
                      ),
                    ],
                  ),
                ],
              ),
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
                    label: 'Visits today',
                    value: '12',
                    suffix: '/ 22 planned',
                    fraction: 12 / 22,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Panel(
                  onTap: onTargets,
                  child: _HomeMetric(
                    label: 'Team target',
                    value: '${data.salesPercent}%',
                    fraction: data.salesPercent / 100,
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
              Panel(
                onTap: onPayroll,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: title('November performance', size: 14),
                        ),
                        unverified == 0
                            ? StatusPill.submitted
                            : StatusPill.toVerify,
                      ],
                    ),
                    const SizedBox(height: 4),
                    Caption(
                      unverified == 0
                          ? 'All recommendations are submitted'
                          : '$unverified employees need a payroll recommendation',
                    ),
                  ],
                ),
              ),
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
  Widget build(BuildContext context) {
    final active = data.employees
        .where((person) => person.attendance.onDuty)
        .toList();
    const positions = [(-.68, -.58), (.32, -.31), (-.49, .24), (.66, .56)];
    return Scaffold(
      appBar: pageBar('Team map', trailing: const Caption('Updated 12:35 PM')),
      body: PageList(
        children: [
          SchematicMap(
            height: 255,
            markers: [
              for (final (index, employee) in active.indexed)
                MapMarker(
                  employee.firstName,
                  positions[index % 4].$1,
                  positions[index % 4].$2,
                  employee.attendance == Attendance.late ? yellow : green,
                ),
            ],
          ),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: title('${active.length} employees on duty'),
                    ),
                    const StatusPill(
                      'Sample locations',
                      green,
                      Color(0xFF163629),
                    ),
                  ],
                ),
                for (final employee in active)
                  InkWell(
                    onTap: () async {
                      final review = await openPage<bool>(
                        context,
                        EmployeePage(data: data, employee: employee),
                      );
                      if (context.mounted && review == true)
                        Navigator.of(context).pop(employee);
                    },
                    child: TextRow(
                      employee.name,
                      '${employee.area} · ${employee.updated}',
                      divider: employee != active.first,
                    ),
                  ),
              ],
            ),
          ),
          const Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        'Location not shown',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    StatusPill('2', muted, line),
                  ],
                ),
                SizedBox(height: 6),
                Caption(
                  'Kiran Rao is on leave. Deepak Varma has not checked in.',
                ),
              ],
            ),
          ),
          const Note(
            'Location is shared only between check-in and check-out, Mon–Sat 9:00 AM – 7:00 PM.',
          ),
        ],
      ),
    );
  }
}

class EmployeePage extends StatelessWidget {
  const EmployeePage({super.key, required this.data, required this.employee});
  final FieldForceData data;
  final Employee employee;

  @override
  Widget build(BuildContext context) {
    final visits = data.visits.where(
      (visit) => visit.employee == employee && visit.id != 'FV-2203',
    );
    final pending = data.count(VisitStatus.pending, employee: employee);
    final hasLocation = employee.attendance.onDuty;
    final isRavi = employee.id == 'BDE-10427';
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
                          Caption('${employee.id} · Hyderabad West'),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 5),
                TextRow(
                  'Checked in',
                  hasLocation
                      ? '${employee.checkIn} · selfie verified'
                      : employee.summary,
                ),
                TextRow(
                  'Last location',
                  hasLocation
                      ? '${employee.area} · ${employee.updated}'
                      : 'Location not shared',
                  divider: true,
                ),
              ],
            ),
          ),
          if (hasLocation)
            SchematicMap(
              height: 110,
              markers: [
                MapMarker(
                  '${employee.firstName} · ${employee.updated}',
                  .05,
                  .05,
                  green,
                ),
              ],
            ),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(child: title("Today's visits", size: 14)),
                    Caption('${employee.visits} of ${employee.planned}'),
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
                title('December target', size: 14),
                ProgressMetric(
                  'Sales value',
                  '₹${employee.sales}L / ₹5L',
                  employee.salesProgress,
                ),
                if (isRavi)
                  const ProgressMetric('Field visits', '58 / 120', 58 / 120),
              ],
            ),
          ),
          Panel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                title('Recent attendance', size: 14),
                if (isRavi) ...[
                  const _HistoryRow(
                    'Mon 30 Nov',
                    '9:22 AM – 6:41 PM',
                    Attendance.present,
                  ),
                  const _HistoryRow(
                    'Sat 28 Nov',
                    '9:51 AM – 6:35 PM',
                    Attendance.late,
                  ),
                  const _HistoryRow(
                    'Fri 27 Nov',
                    '9:28 AM – 6:30 PM',
                    Attendance.present,
                  ),
                ] else
                  _HistoryRow(
                    'Wed 2 Dec',
                    employee.summary,
                    employee.attendance,
                  ),
                TextButton(
                  onPressed: () => openPage<void>(
                    context,
                    EmployeeAttendancePage(employee: employee),
                  ),
                  child: const Text('View attendance history'),
                ),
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

class _HistoryRow extends StatelessWidget {
  const _HistoryRow(this.date, this.time, this.status);
  final String date, time;
  final Attendance status;
  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Caption(date, color: textMain, bold: true),
              Caption(time),
            ],
          ),
        ),
        StatusPill.attendance(status),
      ],
    ),
  );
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
            const Initials('PS', size: 68, color: blue),
            const SizedBox(height: 10),
            title('Priya Sharma', size: 22),
            const SizedBox(height: 5),
            const Caption('Team Lead · TL-2041'),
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
                  const TextRow('Territory', 'Hyderabad West'),
                  TextRow(
                    'Team',
                    '${data.employees.length} employees',
                    divider: true,
                  ),
                  const TextRow('Mobile', '+91 98XXX XX118', divider: true),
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
