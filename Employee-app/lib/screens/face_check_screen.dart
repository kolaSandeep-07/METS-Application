import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../services/device_service.dart';
import '../theme/app_theme.dart';
import 'main_shell.dart';

enum _Scan { ready, scanning, captured }

/// Sign in, step 2 of 2 (PDF page 6).
///
/// DEMO ONLY: captures a selfie but does not perform face matching or
/// liveness detection. Production access must be gated by backend verification.
class FaceCheckScreen extends StatefulWidget {
  const FaceCheckScreen({super.key});

  @override
  State<FaceCheckScreen> createState() => _FaceCheckScreenState();
}

class _FaceCheckScreenState extends State<FaceCheckScreen> {
  _Scan _scan = _Scan.ready;
  Uint8List? _photo;

  void _set(_Scan scan) => setState(() => _scan = scan);

  Future<void> _startScan() async {
    _set(_Scan.scanning);
    final photo = await takePhoto(context, selfie: true);
    if (!mounted) return;
    setState(() {
      _photo = photo;
      if (photo == null) {
        _scan = _Scan.ready; // camera was cancelled
      } else {
        _scan = _Scan.captured;
      }
    });
  }

  void _openApp() {
    // Removes the login screens, so "back" doesn't return to them.
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MainShell()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    // Everything that depends on the scan state, in one place.
    final (title, message, color) = switch (_scan) {
      _Scan.ready => (
        'Look at the camera',
        'Keep your face inside the circle, in good light. '
            'Remove mask, cap or sunglasses.',
        AppColors.cardBorder,
      ),
      _Scan.scanning => (
        'Capturing…',
        'Taking a demo selfie. No biometric check is running.',
        AppColors.primaryLight,
      ),
      _Scan.captured => (
        'Demo capture received',
        'Camera capture succeeded. Face matching and liveness are not performed in this demo.',
        AppColors.approved,
      ),
    };

    final (buttonText, onPressed) = switch (_scan) {
      _Scan.ready => ('Capture demo selfie', _startScan),
      _Scan.scanning => ('Please wait', null), // null = disabled button
      _Scan.captured => ('Continue demo', _openApp),
    };

    final captured = _scan == _Scan.captured;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Face verification'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Text(
              'Step 2 of 2',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: Container(
              width: 220,
              height: 220,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.card,
                border: Border.all(color: color, width: 5),
              ),
              child: _photo == null
                  ? CustomPaint(painter: _FacePainter())
                  : ClipOval(child: Image.memory(_photo!, fit: BoxFit.cover)),
            ),
          ),
          const SizedBox(height: 20),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: AppColors.textSecondary),
          ),
          const SizedBox(height: 20),
          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Column(
                children: [
                  _CheckRow('Camera capture', captured ? true : null),
                  _CheckRow('Face match (not performed)', null),
                  _CheckRow('Liveness (not performed)', null),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 10,
            children: [
              FilledButton(onPressed: onPressed, child: Text(buttonText)),
              const Text(
                'Demo only: this selfie is not saved or used for biometric '
                'verification. Do not use this screen as production authentication.',
                textAlign: TextAlign.center,
                style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// One line of the checklist. passed: null = pending, true / false = result.
class _CheckRow extends StatelessWidget {
  const _CheckRow(this.label, this.passed);

  final String label;
  final bool? passed;

  @override
  Widget build(BuildContext context) {
    final (icon, text, color) = switch (passed) {
      null => (
        Icons.radio_button_unchecked,
        'Pending',
        AppColors.textSecondary,
      ),
      true => (Icons.check_circle_outline, 'Passed', AppColors.approved),
      false => (Icons.cancel_outlined, 'Failed', AppColors.correction),
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        spacing: 10,
        children: [
          Icon(icon, size: 18, color: color),
          Expanded(child: Text(label)),
          Text(text, style: TextStyle(color: color, fontSize: 12)),
        ],
      ),
    );
  }
}

/// The simple face outline inside the circle.
class _FacePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final pen = Paint()
      ..color = AppColors.textSecondary
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3
      ..strokeCap = StrokeCap.round;
    final c = size.center(Offset.zero);

    canvas.drawOval(Rect.fromCenter(center: c, width: 78, height: 102), pen);
    canvas.drawCircle(c + const Offset(-16, -10), 2, pen); // eyes
    canvas.drawCircle(c + const Offset(16, -10), 2, pen);
    canvas.drawLine(c + const Offset(0, -4), c + const Offset(0, 10), pen);
    // Smile: part of an oval, from angle 0.4 sweeping 2.3 radians
    canvas.drawArc(
      Rect.fromCenter(center: c + const Offset(0, 16), width: 28, height: 20),
      0.4,
      2.3,
      false,
      pen,
    );
  }

  @override
  bool shouldRepaint(_FacePainter oldDelegate) => false;
}
