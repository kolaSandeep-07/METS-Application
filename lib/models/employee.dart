/// The logged-in employee (Market Executive / BDE).
///
/// A "model" is a plain Dart class that describes one piece of data.
/// The backend team's FastAPI server will send this as JSON, e.g.
/// { "employee_id": "BDE-10427", "name": "Ravi Kumar", ... }
/// and fromJson() turns that JSON into an Employee object.
class Employee {
  const Employee({
    required this.employeeId,
    required this.name,
    required this.role,
    required this.mobile,
    required this.joined,
    required this.teamLead,
    required this.territory,
    required this.shiftStart,
    required this.shiftEnd,
  });

  final String employeeId;
  final String name;
  final String role; // "Market Executive"
  final String mobile;
  final String joined; // "12 Mar 2025"
  final String teamLead;
  final String territory;
  final String shiftStart; // e.g. "9:30 AM"
  final String shiftEnd; // e.g. "6:30 PM"

  /// "Ravi Kumar" -> "RK" (used in the round avatar)
  String get initials {
    final parts = name.trim().split(RegExp(r'\s+'));
    return parts.take(2).map((p) => p[0].toUpperCase()).join();
  }

  /// Build an Employee from the backend's JSON. Key names are a guess —
  /// confirm them with the backend team when their API is ready.
  factory Employee.fromJson(Map<String, dynamic> json) {
    return Employee(
      employeeId: json['employee_id'] as String,
      name: json['name'] as String,
      role: json['role'] as String,
      mobile: json['mobile'] as String,
      joined: json['joined'] as String,
      teamLead: json['team_lead'] as String,
      territory: json['territory'] as String,
      shiftStart: json['shift_start'] as String,
      shiftEnd: json['shift_end'] as String,
    );
  }
}
