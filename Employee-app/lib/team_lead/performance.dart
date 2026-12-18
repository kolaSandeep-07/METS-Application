import 'package:material_ui/material_ui.dart';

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
                              (((item['achievement_percentage'] as num?)
                                              ?.toDouble() ??
                                          0) /
                                      100)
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
