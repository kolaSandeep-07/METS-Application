import '../models/attendance.dart';
import '../models/employee.dart';
import '../models/payslip.dart';
import '../models/target.dart';
import '../models/visit.dart';

/// Fake data so we can build screens before the backend exists.
///
/// IMPORTANT: screens should only get data through this class (or
/// VisitStore). When the FastAPI backend is ready, you replace these
/// hard-coded values with HTTP calls (e.g. `http.get(Uri.parse('$baseUrl/visits'))`)
/// and the screens don't need to change at all.
class MockData {
  MockData._();

  static const employee = Employee(
    employeeId: 'BDE-10427',
    name: 'Ravi Kumar',
    role: 'Market Executive',
    mobile: '+91 98XXX XX210',
    joined: '12 Mar 2025',
    teamLead: 'Priya Sharma',
    territory: 'Hyderabad West',
    shiftStart: '9:30 AM',
    shiftEnd: '6:30 PM',
  );

  static const shiftStartMinutes = 9 * 60 + 30; // 9:30 AM, to detect "Late"

  // Numbers shown on the Home screen stat cards
  static const visitsDoneToday = 3;
  static const visitsPlannedToday = 6;

  // Performance tab. Home's "Monthly target" also uses salesTarget.
  static final targetMonth = DateTime(2026, 12);
  static const salesTarget = Target(
    label: 'Sales value',
    achieved: 310000,
    goal: 500000,
    isMoney: true,
  );
  static const targets = [
    Target(label: 'Field visits', achieved: 58, goal: 120),
    Target(label: 'New outlets onboarded', achieved: 7, goal: 10),
    Target(label: 'Collections', achieved: 140000, goal: 200000, isMoney: true),
    Target(label: 'Attendance', achieved: 22, goal: 24, unit: 'days'),
  ];
  static const visitsPerWeek = {
    'W45': 24,
    'W46': 28,
    'W47': 31,
    'W48': 26,
    'W49': 18,
  };

  // November is from the design. October and September are made up.
  static final payslips = [
    Payslip(
      month: DateTime(2026, 11),
      creditedOn: '1 Dec',
      accountEnding: '4417',
      earnings: const {
        'Basic + HRA': 22000,
        'Travel allowance (412 km)': 3296,
        'Target incentive': 4000,
      },
      deductions: const {
        'PF': 1800,
        'Professional tax': 200,
        'Loss of pay (1 day)': 733,
      },
      paidDays: 25,
      workingDays: 26,
    ),
    Payslip(
      month: DateTime(2026, 10),
      creditedOn: '1 Nov',
      accountEnding: '4417',
      earnings: const {
        'Basic + HRA': 22000,
        'Travel allowance (390 km)': 3120,
        'Target incentive': 3000,
      },
      deductions: const {'PF': 1800, 'Professional tax': 200},
      paidDays: 26,
      workingDays: 26,
    ),
    Payslip(
      month: DateTime(2026, 9),
      creditedOn: '1 Oct',
      accountEnding: '4417',
      earnings: const {
        'Basic + HRA': 22000,
        'Travel allowance (365 km)': 2920,
        'Target incentive': 2500,
      },
      deductions: const {'PF': 1800, 'Professional tax': 200},
      paidDays: 26,
      workingDays: 26,
    ),
  ];

  // Dropdown choices on the New visit form (ask backend for the real lists)
  static const outletTypes = ['Retailer', 'Distributor', 'Wholesaler'];
  static const purposes = [
    'Order booking',
    'Follow-up',
    'New outlet',
    'Collection',
  ];

  // "final" instead of "const" because DateTime values can't be const.
  static final november = AttendanceMonth(
    month: DateTime(2026, 11),
    totals: const {
      AttendanceStatus.present: 22,
      AttendanceStatus.late: 2,
      AttendanceStatus.leave: 1,
      AttendanceStatus.absent: 1,
    },
    days: [
      _worked(30, (9, 22), (18, 41), 6),
      _worked(28, (9, 51), (18, 35), 5, AttendanceStatus.late),
      _worked(27, (9, 28), (18, 30), 7),
      AttendanceDay(
        date: DateTime(2026, 11, 26),
        status: AttendanceStatus.leave,
        details: 'Casual leave · approved by TL',
      ),
      _worked(25, (9, 19), (18, 52), 6),
      AttendanceDay(
        date: DateTime(2026, 11, 24),
        status: AttendanceStatus.absent,
        details: 'No check-in recorded',
      ),
      _worked(23, (9, 25), (18, 38), 5),
    ],
  );

  /// Shortcut for a normal working day. (9, 22) means 9:22.
  static AttendanceDay _worked(
    int day,
    (int, int) start,
    (int, int) end,
    int visits, [
    AttendanceStatus status = AttendanceStatus.present,
  ]) => AttendanceDay(
    date: DateTime(2026, 11, day),
    status: status,
    checkIn: DateTime(2026, 11, day, start.$1, start.$2),
    checkOut: DateTime(2026, 11, day, end.$1, end.$2),
    details: '$visits visits · GPS verified',
  );

  static const visits = <Visit>[
    Visit(
      id: 'FV-2291',
      outletName: 'Sri Sai Traders',
      area: 'Kukatpally',
      outletType: 'Retailer',
      status: VisitStatus.correction,
      timeLabel: 'Today 11:05 AM',
      location: 'KPHB Colony, Kukatpally',
      contactPerson: 'Mr. Srinivas',
      notes: 'Met owner, discussed new scheme. Will reorder next week.',
      teamLeadComment: 'Please add a shop-front photo with the signboard visible, then resubmit.',
      photos: [VisitPhoto('Shelf display'), VisitPhoto('Counter')],
      orderValue: 12500,
      history: [
        VisitEvent(
          title: 'Correction requested',
          by: 'Priya Sharma',
          time: 'Today 12:30 PM',
          status: VisitStatus.correction,
        ),
        VisitEvent(
          title: 'Submitted for approval',
          by: 'You',
          time: 'Today 11:18 AM',
          status: VisitStatus.pending,
        ),
        VisitEvent(
          title: 'Visit created',
          by: 'You',
          time: 'Today 11:05 AM',
          note: 'GPS verified',
        ),
      ],
    ),
    Visit(
      id: 'FV-2290',
      outletName: 'Lakshmi Agencies',
      area: 'Miyapur',
      outletType: 'Distributor',
      status: VisitStatus.pending,
      timeLabel: 'Today 10:12 AM',
      location: 'Miyapur X Roads',
      photos: [
        VisitPhoto('Shop front'),
        VisitPhoto('Godown'),
        VisitPhoto('Invoice'),
      ],
      history: [
        VisitEvent(
          title: 'Submitted for approval',
          by: 'You',
          time: 'Today 10:20 AM',
          status: VisitStatus.pending,
        ),
        VisitEvent(
          title: 'Visit created',
          by: 'You',
          time: 'Today 10:12 AM',
          note: 'GPS verified',
        ),
      ],
    ),
    Visit(
      id: 'FV-2289',
      outletName: 'Green Mart',
      area: 'Nizampet',
      outletType: 'Retailer',
      status: VisitStatus.pending,
      timeLabel: 'Today 9:48 AM',
      location: 'Nizampet Main Road',
      photos: [VisitPhoto('Shop front'), VisitPhoto('Shelf display')],
      history: [
        VisitEvent(
          title: 'Submitted for approval',
          by: 'You',
          time: 'Today 9:55 AM',
          status: VisitStatus.pending,
        ),
        VisitEvent(
          title: 'Visit created',
          by: 'You',
          time: 'Today 9:48 AM',
          note: 'GPS verified',
        ),
      ],
    ),
    Visit(
      id: 'FV-2281',
      outletName: 'Balaji Kirana',
      area: 'Bachupally',
      outletType: 'Retailer',
      status: VisitStatus.approved,
      timeLabel: 'Tue 1 Dec',
      location: 'Bachupally',
      photos: [VisitPhoto('Shop front')],
      orderValue: 18400,
      history: [
        VisitEvent(
          title: 'Approved',
          by: 'Priya Sharma',
          time: 'Tue 1 Dec 5:10 PM',
          status: VisitStatus.approved,
        ),
        VisitEvent(
          title: 'Submitted for approval',
          by: 'You',
          time: 'Tue 1 Dec 2:05 PM',
          status: VisitStatus.pending,
        ),
        VisitEvent(
          title: 'Visit created',
          by: 'You',
          time: 'Tue 1 Dec 1:50 PM',
          note: 'GPS verified',
        ),
      ],
    ),
    Visit(
      id: 'FV-2279',
      outletName: 'Venkat Stores',
      area: 'JNTU Road',
      outletType: 'Retailer',
      status: VisitStatus.approved,
      timeLabel: 'Tue 1 Dec',
      location: 'JNTU Road',
      purpose: 'Follow-up',
      photos: [VisitPhoto('Shop front')],
      history: [
        VisitEvent(
          title: 'Approved',
          by: 'Priya Sharma',
          time: 'Tue 1 Dec 5:12 PM',
          status: VisitStatus.approved,
        ),
        VisitEvent(
          title: 'Visit created',
          by: 'You',
          time: 'Tue 1 Dec 11:30 AM',
          note: 'GPS verified',
        ),
      ],
    ),
    Visit(
      id: 'FV-2270',
      outletName: 'City Super Market',
      area: 'KPHB',
      outletType: 'Retailer',
      status: VisitStatus.rejected,
      timeLabel: 'Mon 30 Nov',
      location: 'KPHB Phase 3',
      teamLeadComment: 'Outside assigned area',
      photos: [VisitPhoto('Shop front')],
      history: [
        VisitEvent(
          title: 'Rejected',
          by: 'Priya Sharma',
          time: 'Mon 30 Nov 6:00 PM',
          status: VisitStatus.rejected,
        ),
        VisitEvent(
          title: 'Visit created',
          by: 'You',
          time: 'Mon 30 Nov 3:15 PM',
          note: 'GPS verified',
        ),
      ],
    ),
  ];
}
