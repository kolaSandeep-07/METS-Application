import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';

class SalaryScreen extends StatelessWidget {
  const SalaryScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Salary statements')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const Icon(
                    Icons.receipt_long_outlined,
                    size: 44,
                    color: AppColors.textSecondary,
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Salary statements are not available yet',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'The current backend exposes payroll setup and salary assignment endpoints for administrators, but it does not yet provide an employee payslip or salary-history endpoint. No sample salary figures are shown here.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.textSecondary),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
