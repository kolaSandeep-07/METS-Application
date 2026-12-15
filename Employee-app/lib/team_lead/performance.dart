import 'package:material_ui/material_ui.dart';

import 'models.dart';
import 'overview.dart';
import 'ui.dart';

class TargetsPage extends StatelessWidget {
  const TargetsPage({super.key, required this.data, required this.onMonthly});
  final FieldForceData data;
  final VoidCallback onMonthly;

  @override
  Widget build(BuildContext context) {
    final salesOrder = [...data.employees]
      ..sort((a, b) => b.salesProgress.compareTo(a.salesProgress));
    return Column(
      children: [
        ColoredBox(
          color: surface,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(child: title('Team targets', size: 24)),
                const StatusPill('December 2026', textMain, line),
              ],
            ),
          ),
        ),
        Expanded(
          child: PageList(
            children: [
              Panel(
                child: Row(
                  children: [
                    SizedBox.square(
                      dimension: 82,
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          CircularProgressIndicator(
                            value: data.salesPercent / 100,
                            color: lightBlue,
                            backgroundColor: line,
                            strokeWidth: 8,
                            strokeCap: StrokeCap.round,
                          ),
                          Center(
                            child: title('${data.salesPercent}%', size: 19),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 17),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Caption('Team sales value'),
                          Text(
                            '₹${data.salesInLakhs.toStringAsFixed(1)}L of ₹30L',
                            style: const TextStyle(
                              fontSize: 19,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          const Caption(
                            '29 days left',
                            color: green,
                            bold: true,
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    title('Team targets'),
                    ProgressMetric(
                      'Field visits',
                      '${data.fieldVisits} / 720',
                      data.fieldVisits / 720,
                    ),
                    const ProgressMetric(
                      'New outlets onboarded',
                      '38 / 60',
                      38 / 60,
                    ),
                    const ProgressMetric(
                      'Collections',
                      '₹7.9L / ₹12L',
                      7.9 / 12,
                    ),
                  ],
                ),
              ),
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    title('Sales by employee'),
                    for (final employee in salesOrder)
                      ProgressMetric(
                        employee.name,
                        '₹${employee.sales}L / ₹5L',
                        employee.salesProgress,
                        color: employee.salesProgress < .5 ? orange : lightBlue,
                      ),
                  ],
                ),
              ),
              const Note(
                'Only approved and eligible visits count towards targets.',
                icon: Icons.info_outline,
              ),
              primary('Verify monthly performance', onMonthly),
            ],
          ),
        ),
      ],
    );
  }
}

class MonthlyPage extends StatefulWidget {
  const MonthlyPage({super.key, required this.data, required this.onBack});
  final FieldForceData data;
  final VoidCallback onBack;
  @override
  State<MonthlyPage> createState() => _MonthlyPageState();
}

class _MonthlyPageState extends State<MonthlyPage> {
  String? _submittedName;

  Future<void> _review(Employee employee) async {
    final result = await openPage<bool>(
      context,
      _PayrollPage(data: widget.data, employee: employee),
    );
    if (mounted && result == true)
      setState(() => _submittedName = employee.name);
  }

  @override
  Widget build(BuildContext context) {
    final data = widget.data;
    final submitted = data.recommendations.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Material(
          color: surface,
          child: Row(
            children: [
              BackButton(onPressed: widget.onBack),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                  child: title('Monthly performance', size: 20),
                ),
              ),
            ],
          ),
        ),
        Expanded(
          child: PageList(
            children: [
              if (_submittedName != null)
                Semantics(
                  liveRegion: true,
                  child: Panel(
                    color: const Color(0xFF163629),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.check_circle_outline,
                          color: green,
                          size: 20,
                        ),
                        const SizedBox(width: 9),
                        Expanded(
                          child: Caption(
                            'Recommendation for $_submittedName submitted',
                            color: green,
                            bold: true,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Panel(
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: title('November 2026')),
                        Caption(
                          '$submitted of ${data.employees.length} submitted',
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    LinearProgressIndicator(
                      value: submitted / data.employees.length,
                      minHeight: 6,
                      color: lightBlue,
                      backgroundColor: line,
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ],
                ),
              ),
              for (final employee in data.employees)
                EmployeeTile(
                  employee: employee,
                  subtitle: '${employee.performance}% of sales target',
                  trailing: data.recommendations.containsKey(employee.id)
                      ? StatusPill.submitted
                      : StatusPill.toVerify,
                  onTap: () => _review(employee),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _MonthlyNumbers {
  const _MonthlyNumbers(
    this.present,
    this.late,
    this.leave,
    this.absent,
    this.approved,
    this.rejected,
    this.outlets,
    this.collections,
  );
  final int present, late, leave, absent, approved, rejected, outlets;
  final double collections;
  int get paid => present + late + leave;
}

const _monthlyNumbers = {
  'BDE-10427': _MonthlyNumbers(22, 2, 1, 1, 105, 4, 9, 1.8),
  'BDE-10422': _MonthlyNumbers(24, 1, 1, 0, 118, 2, 10, 1.9),
  'BDE-10425': _MonthlyNumbers(23, 2, 1, 0, 110, 3, 9, 1.8),
  'BDE-10418': _MonthlyNumbers(20, 4, 1, 1, 82, 5, 7, 1.4),
  'BDE-10439': _MonthlyNumbers(22, 1, 3, 0, 99, 3, 8, 1.6),
  'BDE-10441': _MonthlyNumbers(18, 4, 1, 3, 78, 6, 6, 1.2),
};

class _PayrollPage extends StatefulWidget {
  const _PayrollPage({required this.data, required this.employee});
  final FieldForceData data;
  final Employee employee;
  @override
  State<_PayrollPage> createState() => _PayrollPageState();
}

class _PayrollPageState extends State<_PayrollPage> {
  final _form = GlobalKey<FormState>();
  final _remarks = TextEditingController();
  PayrollChoice _choice = PayrollChoice.calculated;

  @override
  void dispose() {
    _remarks.dispose();
    super.dispose();
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    if (widget.data.recommend(widget.employee, _choice, _remarks.text)) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final employee = widget.employee;
    final submitted = widget.data.recommendations[employee.id];
    final numbers = _monthlyNumbers[employee.id]!;
    return Scaffold(
      appBar: pageBar(employee.name, trailing: const Caption('November 2026')),
      body: Form(
        key: _form,
        child: PageList(
          children: [
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title('Attendance'),
                  const SizedBox(height: 9),
                  AttendanceCounts([
                    numbers.present,
                    numbers.late,
                    numbers.leave,
                    numbers.absent,
                  ]),
                  const SizedBox(height: 7),
                  TextRow('Paid days', '${numbers.paid} of 26', divider: true),
                ],
              ),
            ),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title('Targets'),
                  ProgressMetric(
                    'Sales value',
                    '₹${(employee.performance * .05).toStringAsFixed(2).replaceFirst(RegExp(r"0$"), "")}L / ₹5L',
                    employee.performance / 100,
                  ),
                  ProgressMetric(
                    'Field visits',
                    '${numbers.approved} / 120',
                    numbers.approved / 120,
                  ),
                  ProgressMetric(
                    'New outlets onboarded',
                    '${numbers.outlets} / 10',
                    numbers.outlets / 10,
                  ),
                  ProgressMetric(
                    'Collections',
                    '₹${numbers.collections}L / ₹2L',
                    numbers.collections / 2,
                  ),
                ],
              ),
            ),
            Panel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  title('Visits'),
                  TextRow('Approved and counted', '${numbers.approved}'),
                  TextRow(
                    'Rejected, not counted',
                    '${numbers.rejected}',
                    divider: true,
                  ),
                ],
              ),
            ),
            if (submitted == null) ...[
              title('Payroll recommendation *', size: 14),
              Panel(
                padding: EdgeInsets.zero,
                child: RadioGroup<PayrollChoice>(
                  groupValue: _choice,
                  onChanged: (choice) {
                    if (choice != null) setState(() => _choice = choice);
                  },
                  child: Column(
                    children: [
                      for (final choice in PayrollChoice.values)
                        RadioListTile<PayrollChoice>(
                          value: choice,
                          title: Text(
                            choice.label,
                            style: const TextStyle(fontSize: 14),
                          ),
                          dense: true,
                          visualDensity: VisualDensity.compact,
                        ),
                    ],
                  ),
                ),
              ),
              const Caption(
                'Remarks (required for a change or hold)',
                color: textMain,
              ),
              TextFormField(
                controller: _remarks,
                minLines: 3,
                maxLines: 6,
                maxLength: 500,
                decoration: const InputDecoration(hintText: 'Add your remarks'),
                validator: (value) =>
                    _choice != PayrollChoice.calculated &&
                        (value?.trim().isEmpty ?? true)
                    ? 'Add remarks for a change or hold.'
                    : null,
              ),
            ] else
              Panel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: title('Payroll recommendation', size: 14),
                        ),
                        StatusPill.submitted,
                      ],
                    ),
                    const SizedBox(height: 8),
                    Caption(submitted.choice.label, color: textMain),
                    if (submitted.remarks.isNotEmpty)
                      Caption(submitted.remarks),
                  ],
                ),
              ),
          ],
        ),
      ),
      bottomNavigationBar: ActionBar(
        child: submitted == null
            ? primary('Submit recommendation', _submit)
            : primary(
                'Back to monthly performance',
                () => Navigator.of(context).pop(),
              ),
      ),
    );
  }
}
