import 'package:material_ui/material_ui.dart';

import '../services/mock_data.dart';
import '../theme/app_theme.dart';
import '../utils/coming_soon.dart';
import 'face_check_screen.dart';

/// Sign in, step 1 of 2 (PDF page 1). Step 2 is the face check.
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _idCtrl = TextEditingController(text: MockData.employee.employeeId);
  final _passwordCtrl = TextEditingController();

  @override
  void dispose() {
    _idCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  void _continue() {
    if (!_formKey.currentState!.validate()) return;

    // TODO: send the ID and password to the backend, and continue only if
    // it says they are correct. The prototype accepts ANY password.
    Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => const FaceCheckScreen()));
  }

  String? _required(String? value) =>
      (value == null || value.trim().isEmpty) ? 'Required' : null;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      // Slivers are scrollable pieces. SliverFillRemaining stretches the dark
      // panel to the bottom, but the page still scrolls on small phones.
      body: CustomScrollView(
        slivers: [
          const SliverToBoxAdapter(child: _Header()),
          SliverFillRemaining(
            hasScrollBody: false,
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: const BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
              ),
              child: Form(
                key: _formKey,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const _Steps(),
                    const SizedBox(height: 16),
                    const Text('Employee ID or mobile'),
                    const SizedBox(height: 6),
                    TextFormField(controller: _idCtrl, validator: _required),
                    const SizedBox(height: 14),
                    const Text('Password'),
                    const SizedBox(height: 6),
                    TextFormField(
                      controller: _passwordCtrl,
                      obscureText: true, // shows dots instead of letters
                      validator: _required,
                      onFieldSubmitted: (_) => _continue(), // Enter key
                    ),
                    Align(
                      alignment: Alignment.centerRight,
                      child: TextButton(
                        onPressed: () =>
                            showComingSoon(context, 'Password reset'),
                        child: const Text('Forgot password?'),
                      ),
                    ),
                    FilledButton(
                      onPressed: _continue,
                      child: const Text('Continue to face check'),
                    ),
                    const SizedBox(height: 14),
                    const _Notice(),
                    const Spacer(), // pushes the version text to the bottom
                    const SizedBox(height: 16),
                    const Text(
                      'v1.0 · Market Executive / BDE',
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
          ),
        ],
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header();

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      bottom: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(24, 48, 24, 32),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 10,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(14),
              ),
              child: const Icon(
                Icons.location_on_outlined,
                color: AppColors.primaryLight,
                size: 28,
              ),
            ),
            const Text(
              'FieldForce',
              style: TextStyle(fontSize: 28, fontWeight: FontWeight.w700),
            ),
            const Text(
              'Sign in to log attendance, field visits and track your targets.',
            ),
          ],
        ),
      ),
    );
  }
}

/// (1) Password ------ (2) Face check
class _Steps extends StatelessWidget {
  const _Steps();

  @override
  Widget build(BuildContext context) {
    Widget number(String n, Color color) => CircleAvatar(
      radius: 12,
      backgroundColor: color,
      child: Text(n, style: const TextStyle(color: Colors.white, fontSize: 12)),
    );

    return Row(
      spacing: 8,
      children: [
        number('1', AppColors.primary),
        const Text('Password', style: TextStyle(fontWeight: FontWeight.w600)),
        const Expanded(child: Divider(color: AppColors.cardBorder)),
        number('2', AppColors.cardBorder),
        const Text(
          'Face check',
          style: TextStyle(color: AppColors.textSecondary),
        ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 10,
        children: [
          Icon(Icons.error_outline, size: 18, color: AppColors.textSecondary),
          Expanded(
            child: Text(
              'Only the registered employee can sign in: a live face check '
              'matches you to the photo enrolled by HR. Location is shared '
              'only while you are checked in.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            ),
          ),
        ],
      ),
    );
  }
}
