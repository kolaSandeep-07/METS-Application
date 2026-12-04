import 'package:material_ui/material_ui.dart';

import '../models/attendance.dart';
import '../services/attendance_store.dart';
import '../services/mock_data.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/pills.dart';
import '../widgets/status_chip.dart';

/// Attendance tab (PDF page 9): month picker, four totals, daily log.
class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});

  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  // Starts on November because that is the month shown in the design.
  bool _showCurrentMonth = false;

  @override
  Widget build(BuildContext context) {
    // Rebuild when the employee checks in or out.
    return ValueListenableBuilder<AttendanceDay?>(
      valueListenable: AttendanceStore.instance.today,
      builder: (context, _, _) {
        final current = AttendanceStore.instance.currentMonth;
        final november = MockData.november;
        final shown = _showCurrentMonth ? current : november;

        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Attendance',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            ),
            actions: [
              // Tapping the pill opens a small menu of months
              PopupMenuButton<bool>(
                tooltip: 'Choose month',
                color: AppColors.card,
                onSelected: (v) => setState(() => _showCurrentMonth = v),
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: true,
                    child: Text(formatMonth(current.month)),
                  ),
                  PopupMenuItem(
                    value: false,
                    child: Text(formatMonth(november.month)),
                  ),
                ],
                child: MonthPill(formatMonth(shown.month)),
              ),
            ],
          ),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                spacing: 8,
                children: [
                  for (final status in AttendanceStatus.values)
                    Expanded(
                      child: _TotalCard(
                        status: status,
                        count: shown.totals[status] ?? 0,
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
              if (shown.days.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 24),
                  child: Text(
                    'No attendance recorded yet',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                )
              else
                // One card holding all rows, with thin lines between them
                Card(
                  child: Column(
                    children: [
                      for (final (i, day) in shown.days.indexed) ...[
                        if (i > 0)
                          const Divider(height: 1, color: AppColors.cardBorder),
                        _DayRow(day: day),
                      ],
                    ],
                  ),
                ),
            ],
          ),
        );
      },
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
