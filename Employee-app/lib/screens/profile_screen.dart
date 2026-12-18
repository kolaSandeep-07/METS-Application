
import 'package:material_ui/material_ui.dart';

import '../services/api_service.dart';
import '../services/employee_profile_store.dart';
import '../services/attendance_store.dart';
import '../services/visit_store.dart';
import '../theme/app_theme.dart';
import '../utils/coming_soon.dart';
import '../widgets/info_row.dart';
import '../widgets/status_chip.dart';
import 'login_screen.dart';
import 'salary_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key, required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final EmployeeProfileStore _profileStore =
      EmployeeProfileStore.instance;

  @override
  void initState() {
    super.initState();
    _profileStore.loadProfile();
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));

    if (name.trim().isEmpty) return 'E';
    if (parts.length == 1) return parts.first[0].toUpperCase();

    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  String _displayDate(String value) {
    if (value.isEmpty) return 'Not available';

    final date = DateTime.tryParse(value);
    if (date == null) return value;

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  Future<void> _logOut() async {
    try {
      await ApiService.instance.logout();
      _profileStore.clearProfile();
      AttendanceStore.instance.clear();
      VisitStore.instance.clear();

      if (!mounted) return;

      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(
          builder: (_) => const LoginScreen(),
        ),
        (route) => false,
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to log out: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _profileStore,
      builder: (context, _) {
        final name = _profileStore.fullName;
        final profile = _profileStore.profile;

        final role = profile?['role']?.toString() ?? 'Employee';
        final employeeCode = _profileStore.employeeCode;

        const line = Divider(
          height: 1,
          color: AppColors.cardBorder,
        );

        return ListView(
          padding: EdgeInsets.zero,
          children: [
            Container(
              color: AppColors.card,
              child: SafeArea(
                bottom: false,
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    spacing: 6,
                    children: [
                      CircleAvatar(
                        radius: 36,
                        backgroundColor: AppColors.primary,
                        child: Text(
                          _initials(name),
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 24,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      Text(
                        name,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        '$role${employeeCode.isNotEmpty ? ' · $employeeCode' : ''}',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      if (_profileStore.isLoading &&
                          !_profileStore.hasProfile)
                        const Padding(
                          padding: EdgeInsets.all(8),
                          child: CircularProgressIndicator(),
                        ),
                      if (_profileStore.error != null) ...[
                        Text(
                          'Unable to load profile: ${_profileStore.error}',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppColors.correction,
                            fontSize: 12,
                          ),
                        ),
                        TextButton(
                          onPressed: () => _profileStore.loadProfile(
                            forceRefresh: true,
                          ),
                          child: const Text('Retry'),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                spacing: 12,
                children: [
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      child: Column(
                        children: [
                          InfoRow(
                            label: 'Team Lead',
                            value: _value(_profileStore.teamLeadName),
                          ),
                          line,
                          InfoRow(
                            label: 'Team',
                            value: _value(_profileStore.teamName),
                          ),
                          line,
                          InfoRow(
                            label: 'Territory',
                            value: _value(_profileStore.territory),
                          ),
                          line,
                          InfoRow(
                            label: 'Mobile',
                            value: _value(_profileStore.mobile),
                          ),
                          line,
                          InfoRow(
                            label: 'Email',
                            value: _value(_profileStore.email),
                          ),
                          line,
                          InfoRow(
                            label: 'Joined',
                            value: _displayDate(
                              _profileStore.dateOfJoining,
                            ),
                          ),
                          line,
                          InfoRow(
                            label: 'Shift',
                            value: _shiftText(),
                          ),
                          line,
                          InfoRow(
                            label: 'Account status',
                            value: _profileStore.isActive
                                ? 'Active'
                                : 'Inactive',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const _LocationCard(),
                  Card(
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        _MenuRow(
                          label: 'Attendance history',
                          onTap: () => widget.onOpenTab(2),
                        ),
                        line,
                        _MenuRow(
                          label: 'Salary statements',
                          onTap: () => Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const SalaryScreen(),
                            ),
                          ),
                        ),
                        line,
                        _MenuRow(
                          label: 'Change password',
                          onTap: () => showComingSoon(
                            context,
                            'Change password',
                          ),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size.fromHeight(50),
                      foregroundColor: AppColors.correction,
                      side: const BorderSide(
                        color: AppColors.correction,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _logOut,
                    child: const Text('Log out'),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  String _value(String value) {
    return value.isEmpty ? 'Not available' : value;
  }

  String _shiftText() {
    final start = _profileStore.shiftStart;
    final end = _profileStore.shiftEnd;

    if (start.isEmpty || end.isEmpty) {
      return 'Not available';
    }

    return '$start – $end';
  }
}

class _LocationCard extends StatelessWidget {
  const _LocationCard();

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Expanded(
                  child: Text(
                    'Location sharing',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                StatusChip(
                  label: 'Consent given',
                  color: AppColors.approved,
                ),
              ],
            ),
            const SizedBox(height: 8),
            const Text(
              'Tracked only between check-in and check-out, Mon–Sat '
              '9:00 AM – 7:00 PM, every 5 minutes. Visible to your Team Lead '
              'and HR. Never tracked after check-out.',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
            TextButton(
              style: TextButton.styleFrom(
                padding: EdgeInsets.zero,
              ),
              onPressed: () => showComingSoon(
                context,
                'Tracking policy',
              ),
              child: const Text('View tracking policy'),
            ),
          ],
        ),
      ),
    );
  }
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({
    required this.label,
    required this.onTap,
  });

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 12,
        ),
        child: Row(
          children: [
            Expanded(child: Text(label)),
            const Icon(
              Icons.chevron_right,
              color: AppColors.textSecondary,
            ),
          ],
        ),
      ),
    );
  }
}
