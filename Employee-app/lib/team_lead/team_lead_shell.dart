import 'package:material_ui/material_ui.dart';

import 'field_work.dart';
import 'field_work_data.dart';
import 'models.dart';
import 'overview.dart';
import 'performance.dart';
import 'reviews.dart';
import 'ui.dart';
import '../screens/login_screen.dart';
import '../services/auth_service.dart';

enum _Tab { home, reviews, team, performance, profile }

class TeamLeadShell extends StatefulWidget {
  const TeamLeadShell({super.key, required this.data, required this.onLogout});
  final FieldForceData data;
  final VoidCallback onLogout;

  @override
  State<TeamLeadShell> createState() => _TeamLeadShellState();
}

class _TeamLeadShellState extends State<TeamLeadShell>
    with WidgetsBindingObserver {
  final _fieldWork = FieldWorkData();
  _Tab _tab = _Tab.home;
  bool _monthly = false;
  VisitStatus _reviewStatus = VisitStatus.pending;
  Employee? _reviewEmployee;
Future<void> _handleLogout() async {
  await AuthService.logout();

  if (!mounted) return;

  Navigator.of(context).pushAndRemoveUntil(
    MaterialPageRoute<void>(
      builder: (_) => const LoginScreen(),
    ),
    (route) => false,
  );
}

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _fieldWork.setForeground(
      lifecycle == null || lifecycle == AppLifecycleState.resumed,
    );
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _fieldWork.setForeground(true);
    } else if (state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _fieldWork.setForeground(false);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _fieldWork.dispose();
    super.dispose();
  }

  void _selectTab(_Tab tab) => setState(() {
    _tab = tab;
    _monthly = false;
    _reviewEmployee = null;
    _reviewStatus = VisitStatus.pending;
  });

  void _reviews({Employee? employee}) => setState(() {
    _tab = _Tab.reviews;
    _reviewEmployee = employee;
    _reviewStatus = VisitStatus.pending;
  });

  void _openMonthly() => setState(() {
    _tab = _Tab.performance;
    _monthly = true;
  });

  Future<void> _openEmployee(Employee employee) async {
    final showReviews = await openPage<bool>(
      context,
      EmployeePage(data: widget.data, employee: employee),
    );
    if (mounted && showReviews == true) _reviews(employee: employee);
  }

  Future<void> _map() async {
    final employee = await openPage<Employee>(
      context,
      TeamMapPage(data: widget.data),
    );
    if (mounted && employee != null) _reviews(employee: employee);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.data,
    builder: (context, _) {
      final data = widget.data;
      final page = switch (_tab) {
        _Tab.home => HomePage(
          data: data,
          onReviews: () => _reviews(),
          onMap: _map,
          onTargets: () => _selectTab(_Tab.performance),
          onPayroll: _openMonthly,
          fieldWork: _fieldWork,
        ),
        _Tab.reviews => ReviewList(
          data: data,
          status: _reviewStatus,
          employee: _reviewEmployee,
          onStatus: (status) => setState(() => _reviewStatus = status),
          onClearEmployee: () => setState(() => _reviewEmployee = null),
        ),
        _Tab.team => TeamPage(
          data: data,
          onMap: _map,
          onEmployee: _openEmployee,
        ),
        _Tab.performance =>
          _monthly
              ? MonthlyPage(
                  data: data,
                  onBack: () => setState(() => _monthly = false),
                )
              : TargetsPage(data: data, onMonthly: _openMonthly),
        _Tab.profile => ProfilePage(
          data: data,
          onTeam: () => _selectTab(_Tab.team),
          onMonthly: _openMonthly,
          onAttendance: () =>
              openPage<void>(context, LeadAttendanceReport(data: _fieldWork)),
          onEmployeeAttendance: () => openPage<void>(
            context,
            EmployeeAttendanceDirectory(employees: data.employees),
          ),
          onLogout: _handleLogout,
        ),
      };
      return Scaffold(
        body: SafeArea(bottom: false, child: page),
        bottomNavigationBar: NavigationBar(
          height: 62,
          selectedIndex: _tab.index,
          backgroundColor: surface,
          indicatorColor: const Color(0xFF263252),
          onDestinationSelected: (index) => _selectTab(_Tab.values[index]),
          destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home, color: lightBlue),
              label: 'Home',
            ),
            NavigationDestination(
              icon: Icon(Icons.fact_check_outlined),
              selectedIcon: Icon(Icons.fact_check, color: lightBlue),
              label: 'Reviews',
            ),
            NavigationDestination(
              icon: Icon(Icons.groups_outlined),
              selectedIcon: Icon(Icons.groups, color: lightBlue),
              label: 'Team',
            ),
            NavigationDestination(
              icon: Icon(Icons.bar_chart_outlined),
              selectedIcon: Icon(Icons.bar_chart, color: lightBlue),
              label: 'Performance',
            ),
            NavigationDestination(
              icon: Icon(Icons.person_outline),
              selectedIcon: Icon(Icons.person, color: lightBlue),
              label: 'Profile',
            ),
          ],
        ),
      );
    },
  );
}



