import 'package:material_ui/material_ui.dart';

import '../models/attendance.dart';
import '../models/visit.dart';
import '../services/attendance_store.dart';
import '../services/mock_data.dart';
import '../services/visit_store.dart';
import '../theme/app_theme.dart';
import '../utils/formatters.dart';
import '../widgets/status_chip.dart';
import 'check_in_screen.dart';
import 'new_visit_screen.dart';
import 'salary_screen.dart';
import 'visit_detail_screen.dart';
import '../services/employee_service.dart';
import '../services/device_service.dart';

/// Home tab (PDF page 2).
///
/// Layout from top to bottom:
///   1. Blue header  – greeting, name, team lead, avatar
///   2. Check-in card – overlaps the blue header
///   3. Two stat cards – visits today, monthly target
///   4. Four quick-action buttons
///   5. "Needs your attention" list
///
/// Check-in and visit data live in shared stores, so this screen only
/// listens to them. (It is a StatefulWidget so that the helper methods
/// below can use `context` directly.)
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key, required this.onOpenTab});

  /// Lets Home ask the shell to switch tabs (e.g. "My visits" -> Visits tab).
  /// Passing a function down like this is called a "callback".
  final ValueChanged<int> onOpenTab;

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  @override
  void initState() {
    super.initState();

    AttendanceStore.instance.refreshToday().catchError((error) {
      debugPrint('Attendance refresh failed: $error');
    });
  }
  void _checkIn() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const CheckInScreen()));
  }

  /// Ask first, because checking out by accident would end the work day.
Future<void> _checkOut() async {
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: const Text('Check out now?'),
      content: const Text('This ends your work day.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(false),
          child: const Text('Cancel'),
        ),
        TextButton(
          onPressed: () => Navigator.of(dialogContext).pop(true),
          child: const Text('Yes, check out'),
        ),
      ],
    ),
  );

  if (confirmed != true || !mounted) return;

  try {
    // Get the current GPS location.
    final location = await DeviceService.instance.currentLocation();

    // Send check-out to FastAPI.
    await EmployeeService.checkOut(
      latitude: location.latitude,
      longitude: location.longitude,
    );

    if (!mounted) return;

    // Update the screen only after backend success.
    AttendanceStore.instance.checkOut();

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Checked out successfully')),
    );
  } catch (e) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Check-out failed: $e')),
    );
  }
}

  void _openSalary() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const SalaryScreen()));
  }

  void _newVisit() {
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const NewVisitScreen()));
  }

  void _openVisit(Visit visit) {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => VisitDetailScreen(visitId: visit.id)),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Rebuild when visits change, so a resubmitted visit leaves the
    // "Needs your attention" list right away.
    return ValueListenableBuilder<List<Visit>>(
      valueListenable: VisitStore.instance.visits,
      builder: (context, visits, _) => _buildPage(visits),
    );
  }

  Widget _buildPage(List<Visit> visits) {
    // Only visits the Team Lead sent back for correction need attention.
    final attention = visits.where((v) => v.needsAttention).toList();

    return ListView(
      padding: EdgeInsets.zero,
      children: [
        // ---- 1 + 2: blue header with the check-in card on top of it ----
        Stack(
          children: [
            // Blue background, only 170 px tall, so the card below
            // sticks out of it (the overlapping look from the design).
            Container(height: 170, color: AppColors.primary),
            SafeArea(
              bottom: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Column(
                  children: [
                    const _GreetingHeader(),
                    const SizedBox(height: 20),
                    ValueListenableBuilder<AttendanceDay?>(
                      valueListenable: AttendanceStore.instance.today,
                      builder: (context, today, _) => _CheckInCard(
                        today: today,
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
              // ---- 3: stat cards side by side ----
              // IntrinsicHeight + stretch = both cards get the same height
              const IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    // Expanded = "take an equal share of the row's width"
                    Expanded(child: _VisitsTodayCard()),
                    SizedBox(width: 12),
                    Expanded(child: _MonthlyTargetCard()),
                  ],
                ),
              ),
              const SizedBox(height: 12),

              // ---- 4: quick actions ----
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
                    onTap: () => widget.onOpenTab(1), // Visits tab
                  ),
                  _QuickAction(
                    icon: Icons.track_changes,
                    label: 'Targets',
                    onTap: () => widget.onOpenTab(3), // Performance tab
                  ),
                  _QuickAction(
                    icon: Icons.receipt_long,
                    label: 'Salary',
                    onTap: _openSalary,
                  ),
                ],
              ),
              const SizedBox(height: 24),

              // ---- 5: needs your attention ----
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  // Expanded so a long title wraps instead of overflowing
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
                // "..." spreads a list of widgets into this children list
                ...attention.map(
                  (v) => Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _AttentionCard(visit: v, onTap: () => _openVisit(v)),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

// ======================================================================
// Small private widgets used only by this screen.
// The "_" at the start of a name makes it private to this file.
// Splitting a big build() into small widgets keeps code readable.
// ======================================================================

class _GreetingHeader extends StatelessWidget {
  const _GreetingHeader();

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Good morning';
    if (hour < 17) return 'Good afternoon';
    return 'Good evening';
  }

  @override
  Widget build(BuildContext context) {
    const employee = MockData.employee;
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(_greeting(), style: const TextStyle(color: Colors.white70)),
              const SizedBox(height: 2),
              Text(
                employee.name,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                'Team Lead: ${employee.teamLead} · ${employee.territory}',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ],
          ),
        ),
        CircleAvatar(
          radius: 22,
          backgroundColor: AppColors.background,
          child: Text(
            employee.initials,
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
    required this.onCheckIn,
    required this.onCheckOut,
  });

  final AttendanceDay? today; // null = not checked in yet
  final VoidCallback onCheckIn;
  final VoidCallback onCheckOut;

  @override
  Widget build(BuildContext context) {
    const employee = MockData.employee;
    final checkIn = today?.checkIn;
    final checkOut = today?.checkOut;

    // Three situations: not checked in, working, finished for the day.
    final (chip, message) = switch ((checkIn, checkOut)) {
      (null, _) => (
        const StatusChip(label: 'Not checked in', color: AppColors.pending),
        'Shift ${employee.shiftStart} – ${employee.shiftEnd} · '
            'Location tracking starts at check-in',
      ),
      (final start?, null) => (
        StatusChip(
          label: 'Checked in ${formatTime(start)}',
          color: AppColors.approved,
        ),
        'Location: ${today?.geo?.place ?? 'not recorded'}',
      ),
      (final start?, final end?) => (
        const StatusChip(label: 'Checked out', color: AppColors.textSecondary),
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
            // No button once the day is finished.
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
  const _VisitsTodayCard();

  @override
  Widget build(BuildContext context) {
    return _StatCard(
      title: 'Visits today',
      child: Text.rich(
        // Text.rich lets one line have different styles ("3" big, "/ 6" small)
        TextSpan(
          children: [
            TextSpan(
              text: '${MockData.visitsDoneToday} ',
              style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
            ),
            TextSpan(
              text: '/ ${MockData.visitsPlannedToday} planned',
              style: const TextStyle(color: AppColors.textSecondary),
            ),
          ],
        ),
      ),
    );
  }
}

class _MonthlyTargetCard extends StatelessWidget {
  const _MonthlyTargetCard();

  @override
  Widget build(BuildContext context) {
    final percent = MockData.salesTarget.progress;
    return _StatCard(
      title: 'Monthly target',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${(percent * 100).round()}%',
            style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: percent,
              minHeight: 6,
              color: AppColors.accent,
              backgroundColor: AppColors.cardBorder,
            ),
          ),
        ],
      ),
    );
  }
}

/// Shared frame for the two stat cards: a small grey title + any content.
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
          // InkWell adds the tap ripple effect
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
  const _AttentionCard({required this.visit, required this.onTap});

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
