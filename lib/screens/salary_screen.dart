import 'package:material_ui/material_ui.dart';

import '../services/mock_data.dart';
import '../theme/app_theme.dart';
import '../utils/coming_soon.dart';
import '../utils/formatters.dart';
import '../widgets/info_row.dart';
import '../widgets/pills.dart';

/// Salary statements (PDF page 10). Opened from Home and Profile.
class SalaryScreen extends StatefulWidget {
  const SalaryScreen({super.key});

  @override
  State<SalaryScreen> createState() => _SalaryScreenState();
}

class _SalaryScreenState extends State<SalaryScreen> {
  int _selected = 0; // position in MockData.payslips (0 = newest)

  @override
  Widget build(BuildContext context) {
    final payslips = MockData.payslips;
    final slip = payslips[_selected];
    const heading = TextStyle(fontWeight: FontWeight.w700);

    return Scaffold(
      appBar: AppBar(title: const Text('Salary statements')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Wrap(
            spacing: 8,
            children: [
              for (final (i, p) in payslips.indexed)
                FilterPill(
                  label: formatMonth(p.month).substring(0, 3), // "Nov"
                  selected: i == _selected,
                  onTap: () => setState(() => _selected = i),
                ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text('Net pay · ${formatMonth(slip.month)}'),
                Text(
                  formatRupees(slip.netPay),
                  style: const TextStyle(
                    fontSize: 30,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  'Credited ${slip.creditedOn} · A/c ending ${slip.accountEnding}',
                  style: const TextStyle(fontSize: 13),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Earnings', style: heading),
                  for (final line in slip.earnings.entries)
                    _AmountRow(
                      label: line.key,
                      value: formatRupees(line.value),
                    ),
                  const Divider(color: AppColors.cardBorder),
                  const Text('Deductions', style: heading),
                  for (final line in slip.deductions.entries)
                    _AmountRow(
                      label: line.key,
                      value: '− ${formatRupees(line.value)}',
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
              child: InfoRow(
                label: 'Paid days',
                value:
                    '${slip.paidDays} of ${slip.workingDays} · from attendance',
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size.fromHeight(52),
                  foregroundColor: AppColors.primaryLight,
                  side: const BorderSide(color: AppColors.primary),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                // TODO: download the PDF from the backend
                onPressed: () => showComingSoon(context, 'Payslip download'),
                icon: const Icon(Icons.download),
                label: const Text('Download payslip (PDF)'),
              ),
              const SizedBox(height: 10),
              const Text(
                'Sample figures for prototype only',
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Like InfoRow, but the label gets all the spare room because the
/// amounts are short.
class _AmountRow extends StatelessWidget {
  const _AmountRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Expanded(
            child: Text(
              label,
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600)),
        ],
      ),
    );
  }
}
