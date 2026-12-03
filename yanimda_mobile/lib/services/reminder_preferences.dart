import 'package:shared_preferences/shared_preferences.dart';

class ReminderSettings {
  final bool enabled;
  final bool medicationsEnabled;
  final bool tasksEnabled;
  final bool appointmentsEnabled;

  const ReminderSettings({
    required this.enabled,
    required this.medicationsEnabled,
    required this.tasksEnabled,
    required this.appointmentsEnabled,
  });
}

class ReminderPreferences {
  ReminderPreferences._();

  static const _enabledKey = 'reminders_enabled';
  static const _medicationsKey = 'reminders_medications';
  static const _tasksKey = 'reminders_tasks';
  static const _appointmentsKey = 'reminders_appointments';

  static Future<ReminderSettings> load() async {
    final prefs = await SharedPreferences.getInstance();

    return ReminderSettings(
      enabled: prefs.getBool(_enabledKey) ?? true,
      medicationsEnabled: prefs.getBool(_medicationsKey) ?? true,
      tasksEnabled: prefs.getBool(_tasksKey) ?? true,
      appointmentsEnabled: prefs.getBool(_appointmentsKey) ?? true,
    );
  }

  static Future<void> setEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, value);
  }

  static Future<void> setMedicationsEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_medicationsKey, value);
  }

  static Future<void> setTasksEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_tasksKey, value);
  }

  static Future<void> setAppointmentsEnabled(bool value) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_appointmentsKey, value);
  }
}
