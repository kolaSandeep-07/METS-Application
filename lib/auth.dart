import 'package:material_ui/material_ui.dart';

import 'face_camera.dart';
import 'ui.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key, required this.app});
  final Widget Function() app;

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> {
  final _form = GlobalKey<FormState>();
  bool _showPassword = false;

  void _continue() {
    if (!_form.currentState!.validate()) return;
    FocusScope.of(context).unfocus();
    openPage<void>(context, FaceVerificationPage(app: widget.app));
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
                  const Caption('Team Lead frontend preview', color: textMain),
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
                      const _Step('1', 'Team Lead ID', active: true),
                      Expanded(
                        child: Container(
                          margin: const EdgeInsets.symmetric(horizontal: 10),
                          height: 1,
                          color: line,
                        ),
                      ),
                      const _Step('2', 'Face check'),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextFormField(
                    textInputAction: TextInputAction.next,
                    decoration: const InputDecoration(
                      labelText: 'Team Lead ID',
                      hintText: 'e.g. TL-DEMO-001',
                    ),
                    validator: (value) => (value?.trim().isEmpty ?? true)
                        ? 'Enter a Team Lead ID.'
                        : null,
                  ),
                  const SizedBox(height: 14),
                  TextFormField(
                    obscureText: !_showPassword,
                    autocorrect: false,
                    enableSuggestions: false,
                    textInputAction: TextInputAction.done,
                    onFieldSubmitted: (_) => _continue(),
                    decoration: InputDecoration(
                      labelText: 'Password (optional)',
                      hintText: 'Leave blank or use test text',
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
                  primary('Continue to face check', _continue),
                  const SizedBox(height: 16),
                  const Panel(
                    color: background,
                    child: Note(
                      'Use any fake Team Lead ID, such as TL-DEMO-001. '
                      'Real credentials will be managed by the backend team.',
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
          'v1.0 · Team Lead frontend preview',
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

enum _FaceState { ready, matched, failed }

class FaceVerificationPage extends StatefulWidget {
  const FaceVerificationPage({super.key, required this.app});
  final Widget Function() app;
  @override
  State<FaceVerificationPage> createState() => _FaceVerificationPageState();
}

class _FaceVerificationPageState extends State<FaceVerificationPage> {
  _FaceState _state = _FaceState.ready;

  @override
  Widget build(BuildContext context) {
    final matched = _state == _FaceState.matched;
    final failed = _state == _FaceState.failed;
    final message = matched
        ? 'Face matched'
        : failed
        ? 'Face not matched'
        : 'Look at the camera';
    return Scaffold(
      backgroundColor: surface,
      appBar: pageBar(
        'Face verification',
        trailing: const Caption('Step 2 of 2'),
      ),
      body: PageList(
        children: [
          const SizedBox(height: 8),
          Center(
            child: Column(
              children: [
                title(message, size: 19),
                const SizedBox(height: 5),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  child: Text(
                    matched
                        ? 'Welcome, Priya Sharma.'
                        : failed
                        ? 'Only the registered employee can sign in.'
                        : 'Keep your face inside the circle, in good light.\nRemove mask, cap or sunglasses.',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: muted,
                      fontSize: 13,
                      height: 1.45,
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (_state == _FaceState.ready)
            const FaceCamera()
          else
            FaceFrame(
              borderColor: matched ? green : salmon,
              child: const Icon(Icons.face_outlined, size: 92, color: muted),
            ),
          const Caption('Simulated verification checks'),
          Panel(
            color: background,
            child: Column(
              children: [
                _FaceCheck(
                  'Liveness (blink + head turn)',
                  matched || failed ? 'Passed' : 'Pending',
                ),
                _FaceCheck(
                  'Match with HR-enrolled photo',
                  matched
                      ? 'Passed'
                      : failed
                      ? 'Failed'
                      : 'Pending',
                ),
                _FaceCheck(
                  'Registered device TL-2041',
                  matched || failed ? 'Passed' : 'Pending',
                ),
                _FaceCheck('Role: Team Lead', matched ? 'Passed' : 'Pending'),
              ],
            ),
          ),
          if (matched)
            const Panel(
              color: background,
              child: Row(
                children: [
                  Initials('PS'),
                  SizedBox(width: 11),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Team Lead',
                          style: TextStyle(fontWeight: FontWeight.w700),
                        ),
                        Caption('Hyderabad West · 6 employees'),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
      bottomNavigationBar: ActionBar(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (matched)
              primary('Open Team Lead app', () {
                Navigator.of(context).pushAndRemoveUntil(
                  MaterialPageRoute<void>(builder: (_) => widget.app()),
                  (_) => false,
                );
              })
            else if (failed)
              primary(
                'Try again',
                () => setState(() => _state = _FaceState.ready),
              )
            else ...[
              Wrap(
                alignment: WrapAlignment.center,
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 8,
                children: [
                  const Caption('Prototype demo'),
                  OutlinedButton(
                    onPressed: () =>
                        setState(() => _state = _FaceState.matched),
                    child: const Text('Match'),
                  ),
                  OutlinedButton(
                    onPressed: () => setState(() => _state = _FaceState.failed),
                    child: const Text('No match'),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'The photo stays on this screen. Match and No match simulate verification.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 11, color: muted),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _FaceCheck extends StatelessWidget {
  const _FaceCheck(this.label, this.state);
  final String label, state;
  @override
  Widget build(BuildContext context) {
    final color = switch (state) {
      'Passed' => green,
      'Failed' => salmon,
      _ => muted,
    };
    final icon = switch (state) {
      'Passed' => Icons.check_circle_outline,
      'Failed' => Icons.cancel_outlined,
      _ => Icons.circle_outlined,
    };
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 9),
          Expanded(child: Caption(label, color: textMain)),
          const SizedBox(width: 7),
          Caption(state, color: color, bold: true),
        ],
      ),
    );
  }
}
