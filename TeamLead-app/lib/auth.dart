import 'package:material_ui/material_ui.dart';

import 'api_service.dart';
import 'ui.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.app});
  final Widget Function() app;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  bool _showPassword = false;
  bool _busy = false;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _continue() async {
    if (_busy || !_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    setState(() => _busy = true);
    try {
      await TeamLeadApiService.instance.login(
        email: _email.text,
        password: _password.text,
      );
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute<void>(builder: (_) => widget.app()),
        (_) => false,
      );
    } on Object catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: surface,
    body: SafeArea(
      child: Form(
        key: _form,
        child: PageList(
          padding: EdgeInsets.zero,
          children: [
            Container(
              color: blue,
              padding: const EdgeInsets.fromLTRB(22, 32, 22, 25),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: surface,
                      borderRadius: BorderRadius.circular(13),
                    ),
                    child: const Icon(
                      Icons.location_on_outlined,
                      color: lightBlue,
                      size: 25,
                    ),
                  ),
                  const SizedBox(height: 12),
                  title('FieldForce', size: 30),
                  const SizedBox(height: 5),
                  const Caption('Team Lead secure sign in', color: textMain),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const _Step('1', 'Work email', active: true),
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 10),
                          height: 1,
                          color: line,
                        ),
                      ),
                      const _Step('2', 'Role check'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    controller: _email,
                    keyboardType: TextInputType.emailAddress,
                    autocorrect: false,
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Work email',
                      hintText: 'Enter your registered email',
                    ),
                    validator: (value) => (value?.trim().isEmpty ?? true)
                        ? 'Enter your work email.'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    controller: _password,
                    obscureText: !_showPassword,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _continue(),
                    decoration: InputDecoration(
                      labelText: 'Password',
                      hintText: 'Enter your account password',
                      suffixIcon: IconButton(
                        tooltip: _showPassword
                            ? 'Hide password'
                            : 'Show password',
                        onPressed: () =>
                            setState(() => _showPassword = !_showPassword),
                        icon: Icon(
                          _showPassword
                              ? Icons.visibility_off_outlined
                              : Icons.visibility_outlined,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  primary(_busy ? 'Signing in...' : 'Sign in', _busy ? null : _continue),
                  const SizedBox(height: 16),
                  const Panel(
                    color: background,
                    child: Note(
                      'Sign in with your registered Team Lead email and password. '
                      'Face matching is not used to grant access until a real provider is configured.',
                      icon: Icons.info_outline,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
    bottomNavigationBar: const SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.all(12),
        child: Text(
          'METS · Team Lead',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 11, color: muted),
        ),
      ),
    ),
  );
}

class _Step extends StatelessWidget {
  const _Step(this.number, this.label, {this.active = false});
  final String number, label;
  final bool active;
  @override
  Widget build(BuildContext context) => Row(
    children: [
      CircleAvatar(
        radius: 11,
        backgroundColor: active ? blue : line,
        child: Text(
          number,
          style: const TextStyle(color: textMain, fontSize: 11),
        ),
      ),
      const SizedBox(width: 6),
      Caption(label, color: active ? textMain : muted, bold: active),
    ],
  );
}
