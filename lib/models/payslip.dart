/// One month's salary statement.
class Payslip {
  const Payslip({
    required this.month,
    required this.creditedOn,
    required this.accountEnding,
    required this.earnings,
    required this.deductions,
    required this.paidDays,
    required this.workingDays,
  });

  final DateTime month;
  final String creditedOn; // "1 Dec"
  final String accountEnding; // last 4 digits only
  final Map<String, int> earnings; // {"Basic + HRA": 22000, ...}
  final Map<String, int> deductions;
  final int paidDays;
  final int workingDays;

  /// Calculated, so it can never disagree with the lines above it.
  int get netPay => _sum(earnings) - _sum(deductions);

  static int _sum(Map<String, int> lines) =>
      lines.values.fold(0, (total, amount) => total + amount);

  /// Key names are a guess: confirm them with the backend team.
  factory Payslip.fromJson(Map<String, dynamic> json) => Payslip(
    month: DateTime.parse(json['month'] as String),
    creditedOn: json['credited_on'] as String,
    accountEnding: json['account_ending'] as String,
    earnings: Map<String, int>.from(json['earnings'] as Map),
    deductions: Map<String, int>.from(json['deductions'] as Map),
    paidDays: json['paid_days'] as int,
    workingDays: json['working_days'] as int,
  );
}
