import 'package:flutter/material.dart';
import 'models/user.dart';
import 'services/auth_service.dart';
import 'screens/auth/login_screen.dart';
import 'screens/dashboard/dashboard_screen.dart';
import 'theme/app_scroll_behavior.dart';
import 'theme/app_theme.dart';

void main() {
  runApp(const DoseCareApp());
}

class DoseCareApp extends StatelessWidget {
  const DoseCareApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'DoseCare',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      scrollBehavior: const AppScrollBehavior(),
      home: const AuthGate(),
    );
  }
}

/// Checks, at app startup, whether a valid stored auth session already
/// exists, and routes straight to the Dashboard instead of forcing an
/// already-logged-in user through Login again.
class AuthGate extends StatefulWidget {
  const AuthGate({super.key});

  @override
  State<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends State<AuthGate> {
  final _authService = AuthService();

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<AppUser?>(
      future: _authService.getCurrentUser(),
      builder: (context, snapshot) {
        if (snapshot.connectionState != ConnectionState.done) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }
        final user = snapshot.data;
        if (user != null) {
          return DashboardScreen(user: user);
        }
        return const LoginScreen();
      },
    );
  }
}
