import 'package:flutter/material.dart';
import '../../models/user.dart';
import '../shell/app_shell.dart';

/// Post-login entry point. main.dart (AuthGate) and LoginScreen already
/// navigate to DashboardScreen(user: ...), so this class keeps that name
/// and hands over to the real app shell (five tabs). Auth code is untouched.
class DashboardScreen extends StatelessWidget {
  final AppUser user;

  const DashboardScreen({super.key, required this.user});

  @override
  Widget build(BuildContext context) => AppShell(user: user);
}
