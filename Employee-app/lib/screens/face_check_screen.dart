
import 'dart:typed_data';

import 'package:camera/camera.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/app_theme.dart';
import 'main_shell.dart';

enum _Scan { ready, scanning, captured }

class FaceCheckScreen extends StatefulWidget {
  const FaceCheckScreen({super.key});

  @override
  State<FaceCheckScreen> createState() => _FaceCheckScreenState();
}

class _FaceCheckScreenState extends State<FaceCheckScreen> {
  _Scan _scan = _Scan.ready;

  CameraController? _cameraController;
  Uint8List? _photo;

  bool _initializing = true;
  String? _cameraError;

  @override
  void initState() {
    super.initState();
    _initializeCamera();
  }

  Future<void> _initializeCamera() async {
    if (mounted) {
      setState(() {
        _initializing = true;
        _cameraError = null;
      });
    }

    try {
      final cameras = await availableCameras();

      if (cameras.isEmpty) {
        throw Exception('No camera was found on this device.');
      }

      final camera = cameras.firstWhere(
        (camera) => camera.lensDirection == CameraLensDirection.front,
        orElse: () => cameras.first,
      );

      final controller = CameraController(
        camera,
        ResolutionPreset.medium,
        enableAudio: false,
      );

      _cameraController = controller;

      await controller.initialize();

      if (!mounted) {
        await controller.dispose();
        return;
      }

      setState(() {
        _initializing = false;
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _initializing = false;
        _cameraError = 'Unable to access the camera: $e';
      });
    }
  }

  Future<void> _capturePhoto() async {
    final controller = _cameraController;

    if (controller == null ||
        !controller.value.isInitialized ||
        controller.value.isTakingPicture) {
      return;
    }

    setState(() {
      _scan = _Scan.scanning;
    });

    try {
      final XFile image = await controller.takePicture();
      final bytes = await image.readAsBytes();

      if (!mounted) return;

      setState(() {
        _photo = bytes;
        _scan = _Scan.captured;
      });

      await controller.dispose();
      _cameraController = null;
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _scan = _Scan.ready;
        _cameraError = 'Could not capture the photo: $e';
      });
    }
  }

  Future<void> _retakePhoto() async {
    setState(() {
      _photo = null;
      _scan = _Scan.ready;
    });

    await _initializeCamera();
  }

  void _openApp() {
    // Demo navigation only. Production access must be gated
    // by backend face verification.
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const MainShell()),
      (route) => false,
    );
  }

  @override
  void dispose() {
    _cameraController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final captured = _scan == _Scan.captured;

    final Color borderColor = captured
        ? AppColors.approved
        : AppColors.cardBorder;

    final String title = switch (_scan) {
      _Scan.ready => 'Look at the camera',
      _Scan.scanning => 'Capturing...',
      _Scan.captured => 'Selfie captured',
    };

    final String message = switch (_scan) {
      _Scan.ready =>
        'Keep your face inside the circle, in good light. '
            'Remove mask, cap or sunglasses.',
      _Scan.scanning => 'Please wait while your selfie is captured.',
      _Scan.captured =>
        'Camera capture succeeded. Face matching and liveness '
            'are not performed in this demo.',
    };

    return Scaffold(
      appBar: AppBar(
        title: const Text('Face verification'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 16),
            child: Text(
              'Step 2 of 2',
              style: TextStyle(
                color: AppColors.textSecondary,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Center(
            child: Container(
              width: 260,
              height: 260,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.card,
                border: Border.all(
                  color: borderColor,
                  width: 5,
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: _buildCameraPreview(),
            ),
          ),

          const SizedBox(height: 20),

          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.textSecondary,
            ),
          ),

          if (_cameraError != null) ...[
            const SizedBox(height: 16),
            Text(
              _cameraError!,
              textAlign: TextAlign.center,
              style: const TextStyle(
                color: AppColors.correction,
                fontSize: 13,
              ),
            ),
          ],

          const SizedBox(height: 20),

          Card(
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 8,
              ),
              child: Column(
                children: [
                  _CheckRow('Camera capture', captured),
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
              if (captured)
                FilledButton(
                  onPressed: _retakePhoto,
                  child: const Text('Retake selfie'),
                )
              else if (_cameraError != null)
                FilledButton(
                  onPressed: _initializeCamera,
                  child: const Text('Retry camera'),
                )
              else
                FilledButton(
                  onPressed: _initializing ||
                          _scan == _Scan.scanning
                      ? null
                      : _capturePhoto,
                  child: Text(
                    _initializing
                        ? 'Starting camera...'
                        : _scan == _Scan.scanning
                            ? 'Please wait...'
                            : 'Capture selfie',
                  ),
                ),

              if (captured)
                FilledButton(
                  onPressed: _openApp,
                  child: const Text('Continue demo'),
                ),

              const Text(
                'Demo only: the selfie is not saved or used for '
                'biometric verification. Face matching and liveness '
                'must be integrated before production use.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCameraPreview() {
    if (_photo != null) {
      return Image.memory(
        _photo!,
        fit: BoxFit.cover,
        width: 260,
        height: 260,
      );
    }

    if (_initializing) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    final controller = _cameraController;

    if (_cameraError != null ||
        controller == null ||
        !controller.value.isInitialized) {
      return const Center(
        child: Icon(
          Icons.camera_alt_outlined,
          size: 65,
          color: AppColors.textSecondary,
        ),
      );
    }

    return CameraPreview(controller);
  }
}

/// One line of the verification checklist.
class _CheckRow extends StatelessWidget {
  const _CheckRow(this.label, this.passed);

  final String label;
  final bool? passed;

  @override
  Widget build(BuildContext context) {
    final (icon, text, color) = switch (passed) {
      null => (
          Icons.radio_button_unchecked,
          'Not run',
          AppColors.textSecondary,
        ),
      true => (
          Icons.check_circle_outline,
          'Passed',
          AppColors.approved,
        ),
      false => (
          Icons.cancel_outlined,
          'Failed',
          AppColors.correction,
        ),
    };

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        spacing: 10,
        children: [
          Icon(icon, size: 18, color: color),
          Expanded(child: Text(label)),
          Text(
            text,
            style: TextStyle(
              color: color,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
