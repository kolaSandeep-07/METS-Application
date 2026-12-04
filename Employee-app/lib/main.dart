import 'package:material_ui/material_ui.dart';

import 'screens/login_screen.dart';
import 'theme/app_theme.dart';

/// Every Dart program starts at main(). runApp() puts our root widget on screen.
void main() {
  runApp(const FieldForceApp());
}

/// Root widget of the app. It never changes, so it is a StatelessWidget.
class FieldForceApp extends StatelessWidget {
  const FieldForceApp({super.key, this.home = const LoginScreen()});

  /// First screen. Tests pass MainShell() here to skip the login.
  final Widget home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'FieldForce',
      debugShowCheckedModeBanner: false, // hides the red "DEBUG" ribbon
      theme: AppTheme.dark,
      home: home,
    );
  }
}
