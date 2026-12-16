
import 'package:material_ui/material_ui.dart';

import '../models/attendance.dart';
import '../services/employee_service.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/pills.dart';
import '../widgets/status_chip.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  late Future<List<AttendanceDay>> _historyFuture;
  DateTime? _selectedMonth;

  @override
  void initState() {
    super.initState();
    _loadHistory();
  }

  void _loadHistory() {
    _historyFuture = EmployeeService.getAttendanceHistory().then(
      (records) => records
          .map(
            (record) => AttendanceDay.fromJson(
              Map<String, dynamic>.from(record),
            ),
          )
          .toList()
        ..sort((a, b) => b.date.compareTo(a.date)),
    );
  }

  Future<void> _refresh() async {
    setState(_loadHistory);
    await _historyFuture;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Attendance',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh attendance',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<List<AttendanceDay>>(
        future: _historyFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Unable to load attendance history'),
                    const SizedBox(height: 8),
                    Text(
                      '${snapshot.error}',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _refresh,
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }

          final allDays = snapshot.data ?? [];

          final months = allDays
              .map((day) => DateTime(day.date.year, day.date.month))
              .toSet()
              .toList()
            ..sort((a, b) => b.compareTo(a));

          final current = DateTime.now();
          final selected = _selectedMonth ??
              (months.contains(DateTime(current.year, current.month))
                  ? DateTime(current.year, current.month)
                  : months.isNotEmpty
                      ? months.first
                      : DateTime(current.year, current.month));

          final days = allDays.where(
            (day) =>
                day.date.year == selected.year &&
                day.date.month == selected.month,
          ).toList();

          final totals = <AttendanceStatus, int>{
            for (final status in AttendanceStatus.values)
              status: days.where((day) => day.status == status).length,
          };

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              if (months.isNotEmpty)
                Align(
                  alignment: Alignment.centerRight,
                  child: PopupMenuButton<DateTime>(
                    tooltip: 'Choose month',
                    color: AppColors.card,
                    onSelected: (month) {
                      setState(() => _selectedMonth = month);
                    },
                    itemBuilder: (_) => months
                        .map(
                          (month) => PopupMenuItem(
                            value: month,
                            child: Text(formatMonth(month)),
                          ),
                        )
                        .toList(),
                    child: MonthPill(formatMonth(selected)),
                  ),
                ),
              const SizedBox(height: 12),
              Row(
                spacing: 8,
                children: [
                  for (final status in AttendanceStatus.values)
                    Expanded(
                      child: _TotalCard(
                        status: status,
                        count: totals[status] ?? 0,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              const Text(
                'DAILY LOG',
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 8),
              if (days.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'No attendance recorded for this month',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              else
                Card(
                  child: Column(
                    children: [
                      for (final (i, day) in days.indexed) ...[
                        if (i > 0)
                          const Divider(
                            height: 1,
                            color: AppColors.cardBorder,
                          ),
                        _DayRow(day: day),
                      ],
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard({required this.status, required this.count});

  final AttendanceStatus status;
  final int count;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                color: StatusChip.attendanceColor(status),
                fontSize: 22,
                fontWeight: FontWeight.w700,
              ),
            ),
            Text(
              status.label,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  const _DayRow({required this.day});

  final AttendanceDay day;

  @override
  Widget build(BuildContext context) {
    final checkIn = day.checkIn;
    final checkOut = day.checkOut;
    final worked = day.worked;

    final times = checkIn == null
        ? '—'
        : '${formatTime(checkIn)} – ${checkOut == null ? 'now' : formatTime(checkOut)}';

    final details = [
      if (worked != null) formatDuration(worked),
      if (checkIn != null && checkOut == null) 'In progress',
      if (day.details.isNotEmpty) day.details,
    ].join(' · ');

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          SizedBox(
            width: 40,
            child: Column(
              children: [
                Text(
                  '${day.date.day}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  formatWeekday(day.date),
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  times,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                Text(
                  details,
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          StatusChip.forAttendance(day.status),
        ],
      ),
    );
  }
}
