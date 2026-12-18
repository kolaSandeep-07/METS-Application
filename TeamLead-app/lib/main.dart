import 'package:material_ui/material_ui.dart';

import 'api_service.dart';

import 'auth.dart';
import 'field_work.dart';
import 'field_work_data.dart';
import 'models.dart';
import 'overview.dart';
import 'performance.dart';
import 'reviews.dart';
import 'ui.dart';

void main() => runApp(const FieldForceApp());

class FieldForceApp extends StatefulWidget {
  const FieldForceApp({super.key});

  @override
  State<FieldForceApp> createState() => _FieldForceAppState();
}

class _FieldForceAppState extends State<FieldForceApp> {
  final _data = FieldForceData();

  @override
  void dispose() {
    _data.dispose();
    super.dispose();
  }

  LoginPage _login() => LoginPage(
    app: () => TeamLeadShell(data: _data, login: _login),
  );

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'FieldForce · Team Lead',
    debugShowCheckedModeBanner: false,
    theme: appTheme(),
    builder: (context, child) => ColoredBox(
      color: const Color(0xFF0C0E14),
      child: Center(
        child: ClipRect(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 490),
            child: child ?? const SizedBox.shrink(),
          ),
        ),
      ),
    ),
    home: _login(),
  );
}

enum _Tab { home, reviews, team, performance, profile }

class TeamLeadShell extends StatefulWidget {
  const TeamLeadShell({super.key, required this.data, required this.login});
  final FieldForceData data;
  final Widget Function() login;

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

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.data.load();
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
          onPayroll: () => ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Payroll recommendations are not available in the current backend API.')),
          ),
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
          onMonthly: () => ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Payroll recommendations are not available in the current backend API.')),
          ),
          onAttendance: () => ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Team Lead personal attendance is not exposed by the current backend API.')),
          ),
          onEmployeeAttendance: () => ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Open a team member to see the attendance record currently returned by the backend. Full history is being integrated.')),
          ),
          onLogout: () async {
            await TeamLeadApiService.instance.logout();
            if (!mounted) return;
            Navigator.of(context).pushAndRemoveUntil(
              MaterialPageRoute<void>(builder: (_) => widget.login()),
              (_) => false,
            );
          },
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
