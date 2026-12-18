import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';

class TargetsScreen extends StatefulWidget {
  const TargetsScreen({super.key});
  @override
  State<TargetsScreen> createState() => _TargetsScreenState();
}

class _TargetsScreenState extends State<TargetsScreen> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _performance;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final result = await ApiService.instance.getMyPerformance();
      if (!mounted) return;
      setState(() {
        _performance = result;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  String _amount(dynamic value) {
    if (value == null) return '—';
    final number = num.tryParse(value.toString());
    if (number == null) return value.toString();
    return number % 1 == 0
        ? number.toInt().toString()
        : number.toStringAsFixed(2);
  }

  @override
  Widget build(BuildContext context) {
    final items = (_performance?['performance'] as List?) ?? const [];
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Targets',
          style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            onPressed: _loading ? null : _load,
            icon: const Icon(Icons.refresh),
            tooltip: 'Refresh',
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(onPressed: _load, child: const Text('Retry')),
                  ],
                ),
              ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Assigned targets',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '${_performance?['employee_name'] ?? 'Employee'} · ${_performance?['total_targets'] ?? items.length} targets',
                            style: const TextStyle(
                              color: AppColors.textSecondary,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (items.isEmpty)
                    const Card(
                      child: Padding(
                        padding: EdgeInsets.all(24),
                        child: Center(
                          child: Text('No active targets assigned'),
                        ),
                      ),
                    )
                  else
                    for (final raw in items)
                      if (raw is Map)
                        _TargetCard(
                          target: Map<String, dynamic>.from(raw),
                          amount: _amount,
                        ),
                ],
              ),
            ),
    );
  }
}

class _TargetCard extends StatelessWidget {
  const _TargetCard({required this.target, required this.amount});
  final Map<String, dynamic> target;
  final String Function(dynamic) amount;

  @override
  Widget build(BuildContext context) {
    final available = target['calculation_available'] == true;
    final percentage = num.tryParse(
      target['achievement_percentage']?.toString() ?? '',
    );
    final progress = percentage == null
        ? 0.0
        : (percentage / 100).clamp(0.0, 1.0).toDouble();
    final metric = target['metric']?.toString() ?? 'Target';
    final goal = amount(target['target_value']);
    final achieved = amount(target['achieved_value']);
    final remaining = amount(target['remaining_value']);

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              target['target_name']?.toString() ?? 'Assigned target',
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              'Metric: $metric',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
            const SizedBox(height: 14),
            if (available) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '${percentage!.toStringAsFixed(1)}%',
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    '$achieved / $goal',
                    style: const TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              LinearProgressIndicator(
                value: progress,
                minHeight: 8,
                borderRadius: BorderRadius.circular(5),
                backgroundColor: AppColors.cardBorder,
                color: AppColors.primaryLight,
              ),
              const SizedBox(height: 8),
              Text(
                'Remaining: $remaining',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ] else
              Text(
                target['message']?.toString() ??
                    'Progress is not available for this metric yet.',
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 13,
                ),
              ),
          ],
        ),
      ),
    );
  }
}
