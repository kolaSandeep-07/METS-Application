
import 'package:material_ui/material_ui.dart';

import '../services/auth_service.dart';
import '../services/employee_service.dart';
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
  late Future<Map<String, dynamic>> _profileFuture;

  @override
  void initState() {
    super.initState();
    _profileFuture = _loadProfile();
  }

  Future<Map<String, dynamic>> _loadProfile() async {
    final results = await Future.wait([
      EmployeeService.getMyProfile(),
      EmployeeService.getCurrentUser(),
    ]);

    return {
      'profile': results[0],
      'user': results[1],
    };
  }

  String _formatDate(dynamic value) {
    if (value == null || value.toString().isEmpty) {
      return 'Not available';
    }

    final date = DateTime.tryParse(value.toString());
    if (date == null) return value.toString();

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'E';

    if (parts.length == 1) {
      return parts.first[0].toUpperCase();
    }

    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  Future<void> _logOut() async {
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
  Widget build(BuildContext context) {
    return FutureBuilder<Map<String, dynamic>>(
      future: _profileFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: CircularProgressIndicator(),
          );
        }

        if (snapshot.hasError) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Unable to load profile'),
                  const SizedBox(height: 8),
                  Text(
                    snapshot.error.toString(),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 16),
                  ElevatedButton(
                    onPressed: () {
                      setState(() {
                        _profileFuture = _loadProfile();
                      });
                    },
                    child: const Text('Retry'),
                  ),
                ],
              ),
            ),
          );
        }

        final data = snapshot.data!;
        final profile =
            Map<String, dynamic>.from(data['profile']);
        final user =
            Map<String, dynamic>.from(data['user']);

        final name = user['full_name']?.toString() ?? 'Employee';
        final employeeCode =
            profile['employee_code']?.toString() ?? 'Not available';
        final mobile =
            profile['mobile']?.toString() ?? 'Not available';
        final territory =
            profile['territory']?.toString() ?? 'Not assigned';
        final joined = _formatDate(profile['date_of_joining']);
        final active = profile['is_active'] == true;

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
                        '$employeeCode · ${user['role'] ?? 'Employee'}',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                        ),
                      ),
                      StatusChip(
                        label: active ? 'Active' : 'Inactive',
                        color: active
                            ? AppColors.approved
                            : AppColors.correction,
                      ),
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
                            label: 'Email',
                            value: user['email']?.toString() ??
                                'Not available',
                          ),
                          line,
                          const InfoRow(
                            label: 'Team Lead',
                            value: 'Not available',
                          ),
                          line,
                          InfoRow(
                            label: 'Territory',
                            value: territory,
                          ),
                          line,
                          InfoRow(
                            label: 'Mobile',
                            value: mobile,
                          ),
                          line,
                          InfoRow(
                            label: 'Joined',
                            value: joined,
                          ),
                          line,
                          InfoRow(
                            label: 'Shift',
                            value:
                                '${profile['shift_start'] ?? '--'} - '
                                '${profile['shift_end'] ?? '--'}',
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
              'Tracked only between check-in and check-out, '
              'Mon–Sat 9:00 AM – 7:00 PM, every 5 minutes. '
              'Visible to your Team Lead and HR. '
              'Never tracked after check-out.',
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
