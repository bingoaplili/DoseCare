import 'package:flutter/material.dart';
import '../models/user.dart';
import '../screens/hub/health_hub_screen.dart';
import '../screens/hub/health_library_screen.dart';
import '../screens/hub/section_screen.dart';
import '../screens/hub/settings_screen.dart';

/// One place that knows how to open the secondary (non-tab) destinations,
/// so the dashboard header, quick-access tiles and Health Hub all agree.
class AppNavigator {
  AppNavigator._();

  static void _push(BuildContext context, Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  static void openHealthHub(BuildContext context, AppUser user) =>
      _push(context, HealthHubScreen(user: user));

  static void openHealthLibrary(BuildContext context) =>
      _push(context, const HealthLibraryScreen());

  static void openSettings(BuildContext context, AppUser user) =>
      _push(context, SettingsScreen(user: user));

  static void openNotifications(BuildContext context) => _push(
        context,
        const SectionScreen(
          title: 'Notification Center',
          icon: Icons.notifications_none_rounded,
          heading: "You're all caught up",
          message: 'Reminders, refill alerts and expiry notices appear here.',
        ),
      );

  static void openPrescriptions(BuildContext context) => _push(
        context,
        const SectionScreen(
          title: 'Prescriptions & History',
          icon: Icons.description_outlined,
          heading: 'No prescriptions yet',
          message: 'Saved prescriptions, attached photos and your history are organized here.',
        ),
      );

  static void openRecords(BuildContext context) => _push(
        context,
        const SectionScreen(
          title: 'Medical Records',
          icon: Icons.science_outlined,
          heading: 'No records yet',
          message: 'Lab reports and documents are stored here by date and medical field.',
        ),
      );

  static void openUserManagement(BuildContext context) => _push(
        context,
        const SectionScreen(
          title: 'User Management',
          icon: Icons.admin_panel_settings_outlined,
          heading: 'Just you for now',
          message: 'Roles and access permissions for your account are managed here.',
        ),
      );
}
