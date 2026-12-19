import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import '../theme/app_theme.dart';

class SalaryScreen extends StatefulWidget {
  const SalaryScreen({super.key});

  @override
  State<SalaryScreen> createState() => _SalaryScreenState();
}

class _SalaryScreenState extends State<SalaryScreen> {
  late Future<List<Map<String, dynamic>>> _statements;

  @override
  void initState() {
    super.initState();
    _statements = ApiService.instance.getMySalaryStatements();
  }

  String _money(dynamic value) {
    final amount = double.tryParse(value?.toString() ?? '') ?? 0;
    return '₹${amount.toStringAsFixed(2)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Salary statements')),
      body: FutureBuilder<List<Map<String, dynamic>>>(
        future: _statements,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Text('Unable to load salary statements: ${snapshot.error}'),
              ),
            );
          }
          final records = snapshot.data ?? const [];
          if (records.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.receipt_long_outlined, size: 44, color: AppColors.textSecondary),
                    SizedBox(height: 12),
                    Text('No paid salary statements are available yet.',
                        textAlign: TextAlign.center,
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
                    SizedBox(height: 8),
                    Text('Statements appear after Admin approval and payment recording.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.textSecondary)),
                  ],
                ),
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: records.length,
            itemBuilder: (context, index) {
              final record = records[index];
              final earnings = Map<String, dynamic>.from(record['earnings'] ?? {});
              final deductions = Map<String, dynamic>.from(record['deductions'] ?? {});
              final deductionTotal = deductions.values.fold<double>(
                0, (sum, value) => sum + (double.tryParse(value.toString()) ?? 0));
              return Card(
                margin: const EdgeInsets.only(bottom: 14),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('${record['period_start'] ?? 'Payroll period'} – ${record['period_end'] ?? ''}',
                          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 8),
                      Text('Gross earnings  ${_money(record['gross_pay'])}'),
                      for (final item in earnings.entries)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text('  ${item.key}: ${_money(item.value)}'),
                        ),
                      const Divider(height: 18),
                      Text('Deductions  ${_money(deductionTotal)}'),
                      for (final item in deductions.entries)
                        Padding(
                          padding: const EdgeInsets.only(top: 3),
                          child: Text('  ${item.key}: ${_money(item.value)}'),
                        ),
                      const Divider(height: 18),
                      Text('Net pay  ${_money(record['net_pay'])}',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Text('Payment status: ${record['payment_status']}',
                          style: const TextStyle(color: AppColors.textSecondary)),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
