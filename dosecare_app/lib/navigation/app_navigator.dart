import 'package:flutter/material.dart';
import '../models/user.dart';
import '../screens/adherence/adherence_screen.dart';
import '../screens/adherence/dose_history_screen.dart';
import '../screens/doctors/appointment_detail_screen.dart';
import '../screens/doctors/appointments_screen.dart';
import '../screens/prescription_scan/prescription_scanner_screen.dart';
import '../screens/doctors/doctor_organizer_screen.dart';
import '../screens/folders/medical_folders_screen.dart';
import '../screens/medicine_info/medicine_info_screen.dart';
import '../screens/prescriptions/prescription_history_screen.dart';
import '../screens/records/lab_reports_screen.dart';
import '../state/care_controller.dart';
import '../screens/hub/health_library_screen.dart';
import '../screens/family/family_screen.dart';
import '../screens/reminders/medicine_reminders_screen.dart';
import '../screens/hub/section_screen.dart';
import '../screens/hub/settings_screen.dart';

/// One place that knows how to open the secondary (non-tab) destinations,
/// so the dashboard header, quick-access tiles and Health Hub all agree.
class AppNavigator {
  AppNavigator._();

  // Every opener returns a Future that completes when the screen is closed, so
  // the caller (e.g. the Health Hub tab) can refresh what it shows.
  static Future<void> _push(BuildContext context, Widget page) =>
      Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => page));

  /// The Adherence dashboard (upper-right button on Today).
  static Future<void> openAdherence(BuildContext context, CareController care) =>
      _push(context, AdherenceScreen(care: care, standalone: true));

  static Future<void> openAppointments(BuildContext context, CareController care) =>
      _push(context, AppointmentsScreen(care: care));

  static Future<void> openAppointment(BuildContext context, CareController care, int id) =>
      _push(context, AppointmentDetailScreen(care: care, appointmentId: id));

  static Future<void> openFamily(BuildContext context) => _push(context, const FamilyScreen());

  static Future<void> openMedicineReminders(BuildContext context, CareController care) =>
      _push(context, MedicineRemindersScreen(care: care));

  static Future<void> openScanner(BuildContext context, CareController care) =>
      _push(context, PrescriptionScannerScreen(care: care));

  static Future<void> openHealthLibrary(BuildContext context) =>
      _push(context, const HealthLibraryScreen());

  static Future<void> openSettings(BuildContext context, AppUser user) =>
      _push(context, SettingsScreen(user: user));

  static Future<void> openNotifications(BuildContext context) => _push(
        context,
        const SectionScreen(
          title: 'Notification Center',
          icon: Icons.notifications_none_rounded,
          heading: "You're all caught up",
          message: 'Reminders, refill alerts and expiry notices appear here.',
        ),
      );

  // Weeks 7-10: the modules below need the shared CareController so that
  // changes (new doctor, deleted prescription, ...) refresh the main tabs too.

  static Future<void> openPrescriptions(BuildContext context, CareController care) =>
      _push(context, PrescriptionHistoryScreen(care: care));

  static Future<void> openMedicineInfo(BuildContext context, CareController care) =>
      _push(context, MedicineInfoScreen(care: care));

  static Future<void> openDoctors(BuildContext context, CareController care) =>
      _push(context, DoctorOrganizerScreen(care: care));

  static Future<void> openMedicalFields(BuildContext context, CareController care) =>
      _push(context, MedicalFoldersScreen(care: care));

  static Future<void> openRecords(BuildContext context) => _push(context, const LabReportsScreen());

  static Future<void> openDoseHistory(BuildContext context, CareController care) =>
      _push(context, DoseHistoryScreen(care: care));

  static Future<void> openUserManagement(BuildContext context) => _push(
        context,
        const SectionScreen(
          title: 'User Management',
          icon: Icons.admin_panel_settings_outlined,
          heading: 'Just you for now',
          message: 'Roles and access permissions for your account are managed here.',
        ),
      );
}
