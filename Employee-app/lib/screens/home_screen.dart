
import 'package:material_ui/material_ui.dart';

import '../models/attendance.dart';
import '../models/visit.dart';
import '../services/attendance_store.dart';
import '../services/api_service.dart';
import '../services/employee_profile_store.dart';
import '../services/visit_store.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/status_chip.dart';
import 'new_visit_screen.dart';
import 'salary_screen.dart';
import 'visit_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onOpenTab});

  final ValueChanged<int> onOpenTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  final EmployeeProfileStore _profileStore =
      EmployeeProfileStore.instance;

  @override
  void initState() {
    super.initState();
    _profileStore.loadProfile();
    VisitStore.instance.loadVisits();
    AttendanceStore.instance.loadHistory();
  }

  void _showAttendanceUnavailable(String action) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Attendance verification unavailable'),
        content: Text(
          '$action is blocked until the live face-matching and liveness '
          'provider is connected to the backend. A demo selfie or app login '
          'cannot authorize attendance. No attendance record was created.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  void _checkIn() => _showAttendanceUnavailable('Check-in');

  void _checkOut() => _showAttendanceUnavailable('Check-out');

  void _openSalary() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const SalaryScreen()),
    );
  }

  void _newVisit() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const NewVisitScreen()),
    );
  }

  void _openVisit(Visit visit) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => VisitDetailScreen(visitId: visit.id),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _profileStore,
      builder: (context, _) {
        return ValueListenableBuilder<List<Visit>>(
          valueListenable: VisitStore.instance.visits,
          builder: (context, visits, _) => _buildPage(visits),
        );
      },
    );
  }

  Widget _buildPage(List<Visit> visits) {
    final attention = visits.where((v) => v.needsAttention).toList();
    final now = DateTime.now();
    final visitsToday = visits.where((v) => v.visitDate != null && v.visitDate!.year == now.year && v.visitDate!.month == now.month && v.visitDate!.day == now.day).length;

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        Stack(
          children: [
            Container(height: 170, color: AppColors.primary),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  children: [
                    _GreetingHeader(
                      profileStore: _profileStore,
                      onRetry: () =>
                          _profileStore.loadProfile(forceRefresh: true),
                    ),
                    const SizedBox(height: 20),
                    ValueListenableBuilder<AttendanceDay?>(
                      valueListenable: AttendanceStore.instance.today,
                      builder: (context, today, _) => _CheckInCard(
                        today: today,
                        shiftStart: _profileStore.shiftStart,
                        shiftEnd: _profileStore.shiftEnd,
                        onCheckIn: _checkIn,
                        onCheckOut: _checkOut,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: _VisitsTodayCard(count: visitsToday)),
                    const SizedBox(width: 12),
                    const Expanded(child: _MonthlyTargetCard()),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  _QuickAction(
                    icon: Icons.add,
                    label: 'New visit',
                    onTap: _newVisit,
                  ),
                  _QuickAction(
                    icon: Icons.list_alt,
                    label: 'My visits',
                    onTap: () => widget.onOpenTab(1),
                  ),
                  _QuickAction(
                    icon: Icons.track_changes,
                    label: 'Targets',
                    onTap: () => widget.onOpenTab(3),
                  ),
                  _QuickAction(
                    icon: Icons.receipt_long,
                    label: 'Salary',
                    onTap: _openSalary,
                  ),
                ],
              ),
              const SizedBox(height: 24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Expanded(
                    child: Text(
                      'Needs your attention',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () => widget.onOpenTab(1),
                    child: const Text('See all'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              if (attention.isEmpty)
                const Text(
                  'All caught up!',
                  style: TextStyle(color: AppColors.textSecondary),
                )
              else
                ...attention.map(
                  (v) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _AttentionCard(
                      visit: v,
                      onTap: () => _openVisit(v),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GreetingHeader extends StatelessWidget {
  const _GreetingHeader({
    required this.profileStore,
    required this.onRetry,
  });

  final EmployeeProfileStore profileStore;
  final VoidCallback onRetry;

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (name.trim().isEmpty) return 'E';
    if (parts.length == 1) return parts.first[0].toUpperCase();
    return '${parts.first[0]}${parts.last[0]}'.toUpperCase();
  }

  @override
  Widget build(BuildContext context) {
    final name = profileStore.fullName;
    final teamLead = profileStore.teamLeadName;
    final territory = profileStore.territory;

    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _greeting(),
                style: const TextStyle(color: Colors.white70),
              ),
              const SizedBox(height: 2),
              Text(
                profileStore.isLoading && !profileStore.hasProfile
                    ? 'Loading profile...'
                    : name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              const SizedBox(height: 2),
              Text(
                [
                  if (teamLead.isNotEmpty) 'Team Lead: $teamLead',
                  if (territory.isNotEmpty) territory,
                ].join(' · ').isEmpty
                    ? 'Employee profile'
                    : [
                        if (teamLead.isNotEmpty) 'Team Lead: $teamLead',
                        if (territory.isNotEmpty) territory,
                      ].join(' · '),
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 12,
                ),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
              if (profileStore.error != null) ...[
                const SizedBox(height: 4),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Profile could not be loaded.',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    TextButton(
                      onPressed: onRetry,
                      child: const Text(
                        'Retry',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),
        CircleAvatar(
          radius: 22,
          backgroundColor: AppColors.background,
          child: Text(
            _initials(name),
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
    );
  }
}

class _CheckInCard extends StatelessWidget {
  const _CheckInCard({
    required this.today,
    required this.shiftStart,
    required this.shiftEnd,
    required this.onCheckIn,
    required this.onCheckOut,
  });

  final AttendanceDay? today;
  final String shiftStart;
  final String shiftEnd;
  final VoidCallback onCheckIn;
  final VoidCallback onCheckOut;

  @override
  Widget build(BuildContext context) {
    final checkIn = today?.checkIn;
    final checkOut = today?.checkOut;

    final shift = shiftStart.isNotEmpty && shiftEnd.isNotEmpty
        ? 'Shift $shiftStart – $shiftEnd'
        : 'Shift timings unavailable';

    final (chip, message) = switch ((checkIn, checkOut)) {
      (null, _) => (
          const StatusChip(
            label: 'Not checked in',
            color: AppColors.pending,
          ),
          '$shift · Attendance is blocked until live face verification '
              'is configured',
        ),
      (final start?, null) => (
          StatusChip(
            label: 'Checked in ${formatTime(start)}',
            color: AppColors.approved,
          ),
          'Location: ${today?.geo?.place ?? 'not recorded'}',
        ),
      (final start?, final end?) => (
          const StatusChip(
            label: 'Checked out',
            color: AppColors.textSecondary,
          ),
          '${formatTime(start)} – ${formatTime(end)} · '
              '${formatDuration(end.difference(start))} worked',
        ),
    };

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Today · ${formatShortDate(DateTime.now())}',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                chip,
              ],
            ),
            const SizedBox(height: 8),
            Text(
              message,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
            if (checkOut == null) ...[
              const SizedBox(height: 16),
              FilledButton(
                onPressed: checkIn == null ? onCheckIn : onCheckOut,
                child: Text(checkIn == null ? 'Check in now' : 'Check out'),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _VisitsTodayCard extends StatelessWidget {
  const _VisitsTodayCard({required this.count});
  final int count;

  @override
  Widget build(BuildContext context) {
    return _StatCard(
      title: 'Visits today',
      child: Text(
        '$count',
        style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
      ),
    );
  }
}

class _MonthlyTargetCard extends StatefulWidget {
  const _MonthlyTargetCard();

  @override
  State<_MonthlyTargetCard> createState() => _MonthlyTargetCardState();
}

class _MonthlyTargetCardState extends State<_MonthlyTargetCard> {
  double? _progress;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await ApiService.instance.getMyPerformance();
      final items = (data['performance'] as List?) ?? const [];
      final supported = items.whereType<Map>().where((item) =>
        item['calculation_available'] == true &&
        item['achievement_percentage'] != null
      ).toList();
      if (!mounted) return;
      setState(() {
        _progress = supported.isEmpty
            ? null
            : (num.parse(supported.first['achievement_percentage'].toString()) / 100)
                .clamp(0.0, 1.0).toDouble();
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final percent = _progress;
    return _StatCard(
      title: 'Target achievement',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            _loading ? 'Loading...' : percent == null ? 'Not available' : '${(percent * 100).round()}%',
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          LinearProgressIndicator(
            value: percent,
            minHeight: 6,
            color: AppColors.accent,
            backgroundColor: AppColors.cardBorder,
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 8),
            child,
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  const _QuickAction({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 4),
        child: Card(
          child: InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Column(
                children: [
                  Icon(icon, color: AppColors.primaryLight),
                  const SizedBox(height: 6),
                  Text(label, style: const TextStyle(fontSize: 12)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AttentionCard extends StatelessWidget {
  const _AttentionCard({
    required this.visit,
    required this.onTap,
  });

  final Visit visit;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      visit.title,
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  StatusChip.forVisit(visit.status),
                ],
              ),
              if (visit.teamLeadComment != null) ...[
                const SizedBox(height: 6),
                Text(
                  'TL asked: ${visit.teamLeadComment}',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 13,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
