import 'package:material_ui/material_ui.dart';

import 'api_service.dart';
import 'models.dart';
import 'overview.dart';
import 'performance.dart';
import 'reviews.dart';
import 'ui.dart';

enum _Tab { home, reviews, team, performance, profile }

class TeamLeadShell extends StatefulWidget {
  const TeamLeadShell({super.key, required this.data, required this.login});
  final FieldForceData data;
  final Widget Function() login;

  @override
  State<TeamLeadShell> createState() => _TeamLeadShellState();
}

class _TeamLeadShellState extends State<TeamLeadShell> {
  _Tab _tab = _Tab.home;
  VisitStatus _reviewStatus = VisitStatus.pending;
  Employee? _reviewEmployee;

  @override
  void initState() {
    super.initState();
    widget.data.load();
  }

  void _selectTab(_Tab tab) => setState(() {
    _tab = tab;
    _reviewEmployee = null;
    _reviewStatus = VisitStatus.pending;
  });

  void _reviews({Employee? employee}) => setState(() {
    _tab = _Tab.reviews;
    _reviewEmployee = employee;
    _reviewStatus = VisitStatus.pending;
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
            const SnackBar(
              content: Text(
                'Payroll recommendations are not available in the current backend API.',
              ),
            ),
          ),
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
        _Tab.performance => TargetsPage(data: data),
        _Tab.profile => ProfilePage(
          data: data,
          onTeam: () => _selectTab(_Tab.team),
          onMonthly: () => ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Payroll recommendations are not available in the current backend API.',
              ),
            ),
          ),
          onAttendance: () => ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Team Lead personal attendance is not exposed by the current backend API.',
              ),
            ),
          ),
          onEmployeeAttendance: () => ScaffoldMessenger.of(context)
              .showSnackBar(
                const SnackBar(
                  content: Text(
                    'Open a team member to see the attendance record currently returned by the backend. Full history is being integrated.',
                  ),
                ),
              ),
          onLogout: () async {
            await TeamLeadApiService.instance.logout();
            if (!context.mounted) return;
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
