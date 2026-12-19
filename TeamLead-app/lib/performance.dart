import 'package:material_ui/material_ui.dart';

import 'api_service.dart';

import 'models.dart';
import 'ui.dart';

class TargetsPage extends StatelessWidget {
  const TargetsPage({super.key, required this.data});
  final FieldForceData data;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        ColoredBox(
          color: surface,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(child: title('Team performance', size: 24)),
                const StatusPill('Live data', green, Color(0xFF163629)),
              ],
            ),
          ),
        ),
        Expanded(
          child: PageList(
            children: [
              if (data.loading)
                const Center(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: CircularProgressIndicator(),
                  ),
                )
              else if (data.performanceRecords.isEmpty)
                const EmptyMessage('No team performance records are available.')
              else
                for (final member in data.performanceRecords)
                  Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        title(
                          member['employee_name']?.toString() ?? 'Employee',
                          size: 15,
                        ),
                        const SizedBox(height: 8),
                        for (final item
                            in (member['performance'] as List? ?? const [])
                                .whereType<Map<String, dynamic>>()) ...[
                          Text(
                            item['target_name']?.toString() ??
                                item['metric']?.toString() ??
                                'Target',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                          const SizedBox(height: 4),
                          if (item['calculation_available'] == true)
                            ProgressMetric(
                              '${item['achieved_value']} / ${item['target_value']}',
                              '${(item['achievement_percentage'] as num?)?.toStringAsFixed(1) ?? '0'}%',
                              (((item['achievement_percentage'] as num?)?.toDouble() ?? 0) / 100)
                                  .clamp(0.0, 1.0)
                                  .toDouble(),
                            )
                          else
                            Caption(
                              item['message']?.toString() ??
                                  'Calculation is not available.',
                            ),
                          const SizedBox(height: 8),
                        ],
                      ],
                    ),
                  ),
              const Note(
                'Only performance metrics calculated by the backend are displayed. Sales, collections and payroll figures are not fabricated.',
                icon: Icons.info_outline,
              ),
            ],
          ),
        ),
      ],
    );
  }
}


class PayrollVerificationPage extends StatefulWidget {
  const PayrollVerificationPage({super.key});

  @override
  State<PayrollVerificationPage> createState() => _PayrollVerificationPageState();
}

class _PayrollVerificationPageState extends State<PayrollVerificationPage> {
  late Future<List<Map<String, dynamic>>> _records;
  final Set<int> _saving = {};

  @override
  void initState() {
    super.initState();
    _records = TeamLeadApiService.instance.getPendingPayrollRecords();
  }

  Future<void> _refresh() async {
    setState(() => _records = TeamLeadApiService.instance.getPendingPayrollRecords());
  }

  Future<void> _verify(int id) async {
    setState(() => _saving.add(id));
    try {
      await TeamLeadApiService.instance.verifyPayrollRecord(id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Payroll performance verified.')),
      );
      await _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Verification failed: $error')),
        );
      }
    } finally {
      if (mounted) setState(() => _saving.remove(id));
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Payroll verification')),
    body: FutureBuilder<List<Map<String, dynamic>>>(
      future: _records,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError) {
          return Center(child: Text('Unable to load payroll records: ${snapshot.error}'));
        }
        final records = snapshot.data ?? const [];
        if (records.isEmpty) {
          return const Center(
            child: Padding(
              padding: EdgeInsets.all(24),
              child: Text('No pending payroll records for your assigned team.'),
            ),
          );
        }
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView.builder(
            padding: const EdgeInsets.all(14),
            itemCount: records.length,
            itemBuilder: (context, index) {
              final record = records[index];
              final id = record['id'] as int;
              final performanceRaw = record['performance_snapshot'];
              final attendanceRaw = record['attendance_snapshot'];
              final leaveRaw = record['leave_snapshot'];
              final performance = performanceRaw is Map
                  ? Map<String, dynamic>.from(performanceRaw)
                  : <String, dynamic>{};
              final attendance = attendanceRaw is Map
                  ? Map<String, dynamic>.from(attendanceRaw)
                  : <String, dynamic>{};
              final leave = leaveRaw is Map
                  ? Map<String, dynamic>.from(leaveRaw)
                  : <String, dynamic>{};
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Employee profile #${record['employee_id']}',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      const SizedBox(height: 6),
                      Text('Approved visits: ${performance['approved_visits'] ?? 0}'),
                      Text('Employee visit target: ${performance['visits_target'] ?? '—'}'),
                      Text('Team target context: ${performance['team_visits_target_context'] ?? '—'}'),
                      Text('Achievement: ${performance['visits_achievement_percentage'] ?? 'Not available'}%'),
                      Text('Approved attendance days: ${attendance['approved_days'] ?? 0}'),
                      Text('Approved leave days: ${leave['approved_days'] ?? 0}'),
                      Text('Pending leave days: ${leave['pending_days'] ?? 0}'),
                      const Divider(),
                      const Text('Verify the performance and attendance inputs for this payroll period.'),
                      const SizedBox(height: 10),
                      FilledButton(
                        onPressed: _saving.contains(id) ? null : () => _verify(id),
                        child: Text(_saving.contains(id) ? 'Saving…' : 'Verify performance'),
                      ),
                      const Text(
                        'Verification confirms the performance inputs only; Admin retains payroll approval and payment authority.',
                        style: TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    ),
  );
}
