import 'package:material_ui/material_ui.dart';

import '../services/device_service.dart';
import 'api_service.dart';
import 'ui.dart';

class TeamLeadPersonalAttendancePage extends StatefulWidget {
  const TeamLeadPersonalAttendancePage({super.key});

  @override
  State<TeamLeadPersonalAttendancePage> createState() =>
      _TeamLeadPersonalAttendancePageState();
}

class _TeamLeadPersonalAttendancePageState
    extends State<TeamLeadPersonalAttendancePage> {
  List<Map<String, dynamic>> _history = [];
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  String get _today {
    final now = DateTime.now();
    return '${now.year.toString().padLeft(4, '0')}-'
        '${now.month.toString().padLeft(2, '0')}-'
        '${now.day.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic>? get _todayRecord => _history
      .where((row) => row['attendance_date']?.toString() == _today)
      .firstOrNull;

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final rows = await TeamLeadApiService.instance.getMyAttendanceHistory();
      if (!mounted) return;
      setState(() => _history = rows);
    } on Object catch (error) {
      if (!mounted) return;
      setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit(bool checkIn) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final selfie = await DeviceService.instance.takePhoto(selfie: true);
      if (selfie == null) {
        throw const DeviceException('Selfie capture was cancelled.');
      }
      final location = await DeviceService.instance.currentLocation();
      await TeamLeadApiService.instance.submitMyAttendanceAction(
        checkIn: checkIn,
        latitude: location.latitude,
        longitude: location.longitude,
        selfieBytes: selfie,
      );
      if (!mounted) return;
      notify(context, checkIn ? 'Check-in recorded.' : 'Check-out recorded.');
      await _load();
    } on Object catch (error) {
      if (!mounted) return;
      notify(context, error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final record = _todayRecord;
    final checkedIn = record?['check_in'] != null;
    final checkedOut = record?['check_out'] != null;
    return Scaffold(
      appBar: pageBar('My attendance'),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : PageList(
              children: [
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      title('Today · $_today', size: 15),
                      const SizedBox(height: 8),
                      StatusPill(
                        checkedOut
                            ? 'Checked out'
                            : checkedIn
                                ? 'Checked in'
                                : 'Not checked in',
                        checkedOut || checkedIn ? green : yellow,
                        checkedOut || checkedIn
                            ? const Color(0xFF163629)
                            : const Color(0xFF463418),
                      ),
                      const SizedBox(height: 12),
                      TextRow('Check-in', _time(record?['check_in'])),
                      TextRow('Check-out', _time(record?['check_out']), divider: true),
                      if (record?['approval_status'] != null)
                        TextRow('Approval', record!['approval_status'].toString(), divider: true),
                    ],
                  ),
                ),
                Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      title('Face and location verification', size: 14),
                      const SizedBox(height: 7),
                      const Note(
                        'Check-in and check-out require a live selfie, server-side face matching, liveness verification and GPS. A camera capture alone cannot create attendance.',
                      ),
                      const SizedBox(height: 12),
                      primary(
                        _busy
                            ? 'Please wait...'
                            : checkedIn && !checkedOut
                                ? 'Check out'
                                : 'Check in',
                        _busy || checkedOut ? null : () => _submit(!checkedIn),
                      ),
                      const SizedBox(height: 9),
                      const Caption(
                        'The biometric provider is not configured yet. The backend currently rejects attendance writes with HTTP 503 and does not save an attendance record. This is intentional.',
                      ),
                    ],
                  ),
                ),
                if (_error != null)
                  Panel(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        title('Unable to load attendance', size: 14),
                        const SizedBox(height: 6),
                        Caption(_error!),
                        const SizedBox(height: 10),
                        primary('Retry', _load),
                      ],
                    ),
                  ),
                title('Attendance history'),
                if (_history.isEmpty)
                  const EmptyMessage('No personal attendance records yet.')
                else
                  for (final row in _history)
                    Panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          title(row['attendance_date']?.toString() ?? 'Date unavailable', size: 13),
                          TextRow('Check-in', _time(row['check_in'])),
                          TextRow('Check-out', _time(row['check_out']), divider: true),
                        ],
                      ),
                    ),
              ],
            ),
    );
  }

  String _time(dynamic value) {
    if (value == null) return '—';
    final parsed = DateTime.tryParse(value.toString())?.toLocal();
    if (parsed == null) return value.toString();
    final hour = parsed.hour % 12 == 0 ? 12 : parsed.hour % 12;
    return '$hour:${parsed.minute.toString().padLeft(2, '0')} '
        '${parsed.hour >= 12 ? 'PM' : 'AM'}';
  }
}
