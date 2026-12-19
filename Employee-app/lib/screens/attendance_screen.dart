import 'package:material_ui/material_ui.dart';

import '../models/attendance.dart';
import '../services/attendance_store.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/status_chip.dart';

class AttendanceScreen extends StatefulWidget {
  const AttendanceScreen({super.key});
  @override
  State<AttendanceScreen> createState() => _AttendanceScreenState();
}

class _AttendanceScreenState extends State<AttendanceScreen> {
  DateTime _selectedMonth = DateTime(DateTime.now().year, DateTime.now().month);

  @override
  void initState() {
    super.initState();
    AttendanceStore.instance.loadHistory();
  }

  @override
  Widget build(BuildContext context) {
    final store = AttendanceStore.instance;
    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final shown = store.monthFor(_selectedMonth);
        return Scaffold(
          appBar: AppBar(
            title: const Text(
              'Attendance',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            ),
            actions: [
              IconButton(
                tooltip: 'Previous month',
                onPressed: () {
                  final month = DateTime(
                    _selectedMonth.year,
                    _selectedMonth.month - 1,
                  );
                  setState(() => _selectedMonth = month);
                },
                icon: const Icon(Icons.chevron_left),
              ),
              Center(child: Text(formatMonth(_selectedMonth))),
              IconButton(
                tooltip: 'Next month',
                onPressed:
                    _selectedMonth.year == DateTime.now().year &&
                        _selectedMonth.month == DateTime.now().month
                    ? null
                    : () {
                        final month = DateTime(
                          _selectedMonth.year,
                          _selectedMonth.month + 1,
                        );
                        setState(() => _selectedMonth = month);
                      },
                icon: const Icon(Icons.chevron_right),
              ),
              const SizedBox(width: 8),
            ],
          ),
          body: store.isLoading && store.history.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : store.error != null && store.history.isEmpty
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(store.error!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        FilledButton(
                          onPressed: () =>
                              store.loadHistory(forceRefresh: true),
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: () => store.loadHistory(forceRefresh: true),
                  child: ListView(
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
                            'No attendance recorded for this month',
                            textAlign: TextAlign.center,
                            style: TextStyle(color: AppColors.textSecondary),
                          ),
                        )
                      else
                        Card(
                          child: Column(
                            children: [
                              for (final (i, day) in shown.days.indexed) ...[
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
                      if (store.error != null)
                        Padding(
                          padding: const EdgeInsets.only(top: 12),
                          child: Text(
                            store.error!,
                            style: const TextStyle(color: AppColors.correction),
                          ),
                        ),
                    ],
                  ),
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
  Widget build(BuildContext context) => Card(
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

class _DayRow extends StatelessWidget {
  const _DayRow({required this.day});
  final AttendanceDay day;

  @override
  Widget build(BuildContext context) {
    final checkIn = day.checkIn;
    final checkOut = day.checkOut;
    final times = checkIn == null
        ? 'No check-in'
        : '${formatTime(checkIn)} – ${checkOut == null ? 'Not checked out' : formatTime(checkOut)}';
    final details = [
      if (day.worked != null) formatDuration(day.worked!),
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
