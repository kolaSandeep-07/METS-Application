/// One monthly goal set by the Team Lead, e.g. "Field visits 58 / 120".
class Target {
  const Target({
    required this.label,
    required this.achieved,
    required this.goal,
    this.isMoney = false,
    this.unit = '',
  });

  final String label;
  final int achieved;
  final int goal;
  final bool isMoney; // true = show as rupees
  final String unit; // e.g. "days"

  /// 0.0 to 1.0, used by the progress bars.
  double get progress => goal == 0 ? 0 : (achieved / goal).clamp(0.0, 1.0);

  /// Key names are a guess: confirm them with the backend team.
  factory Target.fromJson(Map<String, dynamic> json) => Target(
    label: json['label'] as String,
    achieved: json['achieved'] as int,
    goal: json['goal'] as int,
    isMoney: (json['is_money'] as bool?) ?? false,
    unit: (json['unit'] as String?) ?? '',
  );
}
