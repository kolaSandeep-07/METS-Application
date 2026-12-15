import 'package:material_ui/material_ui.dart';

enum Attendance { present, late, leave, absent }

enum VisitStatus { pending, approved, correction, rejected, escalated }

enum PayrollChoice { calculated, changed, hold }

extension AttendanceLabel on Attendance {
  String get label => name[0].toUpperCase() + name.substring(1);
  bool get onDuty => this == Attendance.present || this == Attendance.late;
}

extension VisitStatusLabel on VisitStatus {
  String get label => name[0].toUpperCase() + name.substring(1);
}

extension PayrollLabel on PayrollChoice {
  String get label => switch (this) {
    PayrollChoice.calculated => 'Recommend as calculated',
    PayrollChoice.changed => 'Recommend with a change',
    PayrollChoice.hold => 'Hold for review',
  };
}

class Employee {
  const Employee({
    required this.id,
    required this.name,
    required this.attendance,
    required this.sales,
    required this.performance,
    required this.visits,
    required this.planned,
    this.checkIn,
    this.area,
    this.updated,
  });

  final String id, name, sales;
  final Attendance attendance;
  final int performance, visits, planned;
  final String? checkIn, area, updated;

  String get initials => name.split(' ').map((part) => part[0]).join();
  String get firstName => name.split(' ').first;
  double get salesProgress => double.parse(sales) / 5;
  String get summary => switch (attendance) {
    Attendance.present ||
    Attendance.late => 'In $checkIn · $visits of $planned visits',
    Attendance.leave => 'Casual leave, approved',
    Attendance.absent => 'No check-in today',
  };
}

class Evidence {
  const Evidence(this.label, this.time, this.icon, this.color);
  final String label, time;
  final IconData icon;
  final Color color;
}

class VisitDecision {
  const VisitDecision(this.status, this.time, {this.reason, this.notes});
  final VisitStatus status;
  final DateTime time;
  final String? reason, notes;
}

class Visit {
  Visit({
    required this.id,
    required this.outlet,
    required this.employee,
    required this.area,
    required this.start,
    required this.submitted,
    required this.photos,
    required this.description,
    this.summary = 'Retailer · Order booking',
    this.coordinates = '17.4968° N, 78.3614° E (± 8 m)',
    this.distance = '32 m from the outlet',
    this.mismatch = false,
    this.decision,
  });

  final String id, outlet, area, start, submitted, description, summary;
  final String coordinates, distance;
  final Employee employee;
  final bool mismatch;
  final List<Evidence> photos;
  VisitDecision? decision;

  VisitStatus get status => decision?.status ?? VisitStatus.pending;
  String get fullOutlet => '$outlet, $area';
  bool get needsAttention => mismatch && status == VisitStatus.pending;
}

class Recommendation {
  const Recommendation(this.choice, this.remarks);
  final PayrollChoice choice;
  final String remarks;
}

class FieldForceData extends ChangeNotifier {
  FieldForceData() {
    final [ravi, anjali, farah, suresh, kiran, _] = employees;
    visits = [
      Visit(
        id: 'FV-2293',
        outlet: 'Om Sai Stores',
        employee: anjali,
        area: 'Kondapur',
        start: '11:40 AM',
        submitted: '11:46 AM',
        photos: const [
          Evidence(
            'Shop front',
            '11:41 AM',
            Icons.storefront_outlined,
            Color(0xFF303952),
          ),
          Evidence(
            'Order slip',
            '11:42 AM',
            Icons.receipt_long_outlined,
            Color(0xFF29473C),
          ),
        ],
        description:
            'Confirmed the next delivery and recorded the retailer’s order.',
      ),
      Visit(
        id: 'FV-2292',
        outlet: 'New Bharat Traders',
        employee: suresh,
        area: 'Madhapur',
        start: '11:22 AM',
        submitted: '11:26 AM',
        mismatch: true,
        summary: 'Retailer · Follow-up',
        coordinates: '17.4401° N, 78.3992° E (± 12 m)',
        distance: '1.8 km from the outlet',
        photos: const [
          Evidence(
            'Shop front',
            '11:24 AM',
            Icons.storefront_outlined,
            Color(0xFF303952),
          ),
        ],
        description: 'Discussed the pending payment with the shop manager.',
      ),
      Visit(
        id: 'FV-2291',
        outlet: 'Sri Sai Traders',
        employee: ravi,
        area: 'Kukatpally',
        start: '11:05 AM',
        submitted: '11:11 AM',
        photos: const [
          Evidence(
            'Shop front',
            '11:06 AM',
            Icons.storefront_outlined,
            Color(0xFF303952),
          ),
        ],
        description: 'Confirmed stock availability and the delivery schedule.',
        decision: VisitDecision(
          VisitStatus.correction,
          DateTime(2026, 12, 2, 11, 35),
          reason: 'Photo is missing',
          notes: 'Please add the order slip.',
        ),
      ),
      Visit(
        id: 'FV-2290',
        outlet: 'Lakshmi Agencies',
        employee: ravi,
        area: 'Miyapur',
        start: '10:12 AM',
        submitted: '10:20 AM',
        summary: 'Distributor · Order booking · ₹24,600',
        photos: const [
          Evidence(
            'Shop front',
            '10:14 AM',
            Icons.storefront_outlined,
            Color(0xFF303952),
          ),
          Evidence(
            'Godown',
            '10:15 AM',
            Icons.inventory_2_outlined,
            Color(0xFF514337),
          ),
          Evidence(
            'Invoice',
            '10:17 AM',
            Icons.receipt_long_outlined,
            Color(0xFF29473C),
          ),
        ],
        description: 'Met the owner and checked stock in the godown. Order placed for next week.',
      ),
      Visit(
        id: 'FV-2289',
        outlet: 'Green Mart',
        employee: ravi,
        area: 'Nizampet',
        start: '9:48 AM',
        submitted: '9:54 AM',
        photos: const [
          Evidence(
            'Shop front',
            '9:49 AM',
            Icons.storefront_outlined,
            Color(0xFF303952),
          ),
          Evidence(
            'Order slip',
            '9:51 AM',
            Icons.receipt_long_outlined,
            Color(0xFF29473C),
          ),
        ],
        description:
            'Checked shelf availability and requested a replenishment order.',
      ),
      Visit(
        id: 'FV-2288',
        outlet: 'Metro Wholesale',
        employee: farah,
        area: 'Gachibowli',
        start: '9:40 AM',
        submitted: '9:47 AM',
        summary: 'Distributor · Follow-up',
        photos: const [
          Evidence(
            'Shop front',
            '9:41 AM',
            Icons.storefront_outlined,
            Color(0xFF303952),
          ),
          Evidence(
            'Stock record',
            '9:44 AM',
            Icons.inventory_2_outlined,
            Color(0xFF514337),
          ),
        ],
        description:
            'Reviewed warehouse stock and confirmed the upcoming delivery.',
      ),
      Visit(
        id: 'FV-2203',
        outlet: 'City Retail',
        employee: kiran,
        area: 'Miyapur',
        start: '4:15 PM',
        submitted: '4:25 PM',
        photos: const [
          Evidence(
            'Shop front',
            '4:17 PM',
            Icons.storefront_outlined,
            Color(0xFF303952),
          ),
        ],
        description: 'Recorded a routine stock check.',
        decision: VisitDecision(
          VisitStatus.approved,
          DateTime(2026, 12, 1, 17),
        ),
      ),
    ];
  }

  final employees = const [
    Employee(
      id: 'BDE-10427',
      name: 'Ravi Kumar',
      attendance: Attendance.present,
      sales: '3.1',
      performance: 88,
      checkIn: '9:22 AM',
      area: 'Miyapur',
      updated: '12:35 PM',
      visits: 3,
      planned: 6,
    ),
    Employee(
      id: 'BDE-10422',
      name: 'Anjali Reddy',
      attendance: Attendance.present,
      sales: '3.7',
      performance: 96,
      checkIn: '9:18 AM',
      area: 'Kondapur',
      updated: '12:34 PM',
      visits: 4,
      planned: 6,
    ),
    Employee(
      id: 'BDE-10425',
      name: 'Farah Khan',
      attendance: Attendance.present,
      sales: '3.3',
      performance: 91,
      checkIn: '9:25 AM',
      area: 'Gachibowli',
      updated: '12:31 PM',
      visits: 3,
      planned: 5,
    ),
    Employee(
      id: 'BDE-10418',
      name: 'Suresh Naidu',
      attendance: Attendance.late,
      sales: '2.4',
      performance: 72,
      checkIn: '9:52 AM',
      area: 'Madhapur',
      updated: '12:33 PM',
      visits: 2,
      planned: 5,
    ),
    Employee(
      id: 'BDE-10439',
      name: 'Kiran Rao',
      attendance: Attendance.leave,
      sales: '2.75',
      performance: 84,
      visits: 0,
      planned: 0,
    ),
    Employee(
      id: 'BDE-10441',
      name: 'Deepak Varma',
      attendance: Attendance.absent,
      sales: '1.95',
      performance: 67,
      visits: 0,
      planned: 0,
    ),
  ];

  late final List<Visit> visits;
  final recommendations = {
    'BDE-10422': const Recommendation(PayrollChoice.calculated, ''),
    'BDE-10425': const Recommendation(PayrollChoice.calculated, ''),
  };

  int count(VisitStatus status, {Employee? employee}) => visits
      .where(
        (visit) =>
            visit.status == status &&
            (employee == null || visit.employee == employee),
      )
      .length;

  int attendanceCount(Attendance status) =>
      employees.where((person) => person.attendance == status).length;

  // The December totals already include the seeded historical approval.
  int get approvedToday => visits
      .where(
        (visit) =>
            visit.id != 'FV-2203' && visit.status == VisitStatus.approved,
      )
      .length;
  int get fieldVisits => 328 + approvedToday;
  double get salesInLakhs =>
      17.2 +
      (visits.any(
            (visit) =>
                visit.id == 'FV-2290' && visit.status == VisitStatus.approved,
          )
          ? .246
          : 0);
  int get salesPercent => (salesInLakhs / 30 * 100).round();

  bool decide(
    Visit visit,
    VisitStatus status, {
    String? reason,
    String? notes,
  }) {
    if (visit.status != VisitStatus.pending || status == VisitStatus.pending)
      return false;
    if ((visit.mismatch && status == VisitStatus.approved) ||
        (!visit.mismatch && status == VisitStatus.escalated))
      return false;
    if (status != VisitStatus.approved &&
        ((reason?.trim().isEmpty ?? true) || (notes?.trim().isEmpty ?? true)))
      return false;
    visit.decision = VisitDecision(
      status,
      DateTime.now(),
      reason: reason?.trim(),
      notes: notes?.trim(),
    );
    notifyListeners();
    return true;
  }

  bool recommend(Employee employee, PayrollChoice choice, String remarks) {
    final cleaned = remarks.trim();
    if (recommendations.containsKey(employee.id) ||
        (choice != PayrollChoice.calculated && cleaned.isEmpty))
      return false;
    recommendations[employee.id] = Recommendation(choice, cleaned);
    notifyListeners();
    return true;
  }
}
