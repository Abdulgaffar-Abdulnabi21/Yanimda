import 'care_checkin_reminder_service.dart';
import 'water_reminder_service.dart';

import 'package:timezone/timezone.dart' as tz;

import '../models/appointment_models.dart';
import '../models/medication_models.dart';
import '../models/task_models.dart';
import 'api_client.dart';
import 'notification_service.dart';
import 'reminder_preferences.dart';

/// Data obtained and parsed before modifying any existing phone alarms.
class _ReminderSourceData {
  const _ReminderSourceData({
    this.medications = const <Medication>[],
    this.medicationSchedules = const <String, List<MedicationSchedule>>{},
    this.tasks = const <TaskItem>[],
    this.doneToday = const <String>{},
    this.appointments = const <Appointment>[],
  });

  final List<Medication> medications;
  final Map<String, List<MedicationSchedule>> medicationSchedules;
  final List<TaskItem> tasks;
  final Set<String> doneToday;
  final List<Appointment> appointments;
}

class ReminderSyncService {
  ReminderSyncService._();

  static final ReminderSyncService instance = ReminderSyncService._();

  final ApiClient _apiClient = ApiClient();

  bool _isSyncing = false;
  int _lastScheduledCount = 0;

  static const int _scheduleDaysAhead = 30;
  static const int _maxScheduledNotifications = 400;

  int get lastScheduledCount => _lastScheduledCount;

  Future<int> syncAll() async {
    if (_isSyncing) return _lastScheduledCount;
    _isSyncing = true;

    try {
      await NotificationService.instance.initialize();
      final settings = await ReminderPreferences.load();

      // Prepare every required API response first. If any endpoint is down,
      // keep the reminders already scheduled on this phone untouched.
      _ReminderSourceData sources = const _ReminderSourceData();
      if (settings.enabled) {
        try {
          sources = await _fetchReminderData(
            medicationsEnabled: settings.medicationsEnabled,
            tasksEnabled: settings.tasksEnabled,
            appointmentsEnabled: settings.appointmentsEnabled,
          );
        } catch (_) {
          return _lastScheduledCount;
        }
      }

      // Do not cancel the independently configured daily 'İyiyim' reminder.
      await NotificationService.instance.cancelManagedReminders();
      if (!settings.enabled) {
        _lastScheduledCount = 0;
        return 0;
      }

      var scheduled = 0;
      if (settings.medicationsEnabled) {
        try {
          scheduled += await _syncMedications(
            sources: sources,
            remainingSlots: _maxScheduledNotifications - scheduled,
          );
        } catch (_) {
          // Phone scheduling failures must not block other categories.
        }
      }
      if (settings.tasksEnabled && scheduled < _maxScheduledNotifications) {
        try {
          scheduled += await _syncTasks(
            sources: sources,
            remainingSlots: _maxScheduledNotifications - scheduled,
          );
        } catch (_) {}
      }
      if (settings.appointmentsEnabled &&
          scheduled < _maxScheduledNotifications) {
        try {
          scheduled += await _syncAppointments(
            sources: sources,
            remainingSlots: _maxScheduledNotifications - scheduled,
          );
        } catch (_) {}
      }
      _lastScheduledCount = scheduled;
      return scheduled;
    } finally {
      try { await WaterReminderService.instance.sync(); } catch (_) {}
      try {
        await CareCheckinReminderService.instance.syncFromServer();
      } catch (_) {
        // A separate reminder; failure should not erase other phone alarms.
      }
      _isSyncing = false;
    }
  }

  Future<_ReminderSourceData> _fetchReminderData({
    required bool medicationsEnabled,
    required bool tasksEnabled,
    required bool appointmentsEnabled,
  }) async {
    // Validate the session for a fully empty reminder selection too.
    await _apiClient.dio.get('/auth/me');
    List<Medication> medications = [];
    final medicationSchedules = <String, List<MedicationSchedule>>{};
    List<TaskItem> tasks = [];
    final doneToday = <String>{};
    List<Appointment> appointments = [];

    if (medicationsEnabled) {
      final response = await _apiClient.dio.get('/medications');
      medications = (response.data as List)
          .map((item) => Medication.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList();
      for (final medication in medications.where((item) => item.isActive)) {
        final schedulesResponse = await _apiClient.dio.get(
          '/medications/${medication.id}/schedules',
        );
        final schedules = (schedulesResponse.data as List)
            .map((item) => MedicationSchedule.fromJson(
                Map<String, dynamic>.from(item as Map)))
            .toList();
        if (schedules.any((item) => item.medicationId != medication.id)) {
          throw StateError('İlaç hatırlatma saatleri kimlikleri uyuşmuyor.');
        }
        medicationSchedules[medication.id] = schedules;
      }
    }
    if (tasksEnabled) {
      final response = await _apiClient.dio.get('/tasks');
      tasks = (response.data as List)
          .map((item) => TaskItem.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList();
      final todayResponse = await _apiClient.dio.get('/tasks/today');
      final todayTasks = (todayResponse.data as List)
          .map((item) => TodayTask.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList();
      for (final task in todayTasks) {
        if (task.status != 'pending') doneToday.add(task.taskId);
      }
    }
    if (appointmentsEnabled) {
      final response = await _apiClient.dio.get('/appointments');
      appointments = (response.data as List)
          .map((item) => Appointment.fromJson(Map<String, dynamic>.from(item as Map)))
          .toList();
    }
    return _ReminderSourceData(
      medications: medications,
      medicationSchedules: medicationSchedules,
      tasks: tasks,
      doneToday: doneToday,
      appointments: appointments,
    );
  }

  Future<int> _syncTasks({
    required _ReminderSourceData sources,
    required int remainingSlots,
  }) async {
    if (remainingSlots <= 0) {
      return 0;
    }

    final tasks = sources.tasks;
    final doneToday = sources.doneToday;

    final now = tz.TZDateTime.now(tz.local);
    final today = DateTime(now.year, now.month, now.day);

    var count = 0;

    for (final task in tasks) {
      if (count >= remainingSlots) {
        break;
      }

      if (!task.isActive || task.timeOfDay == null) {
        continue;
      }

      for (var offset = 0; offset < _scheduleDaysAhead; offset++) {
        if (count >= remainingSlots) {
          break;
        }

        final date = today.add(Duration(days: offset));

        if (!_dateAllowed(
          date: date,
          startDate: task.startDate,
          endDate: task.endDate,
          daysOfWeek: task.daysOfWeek,
        )) {
          continue;
        }

        if (offset == 0 && doneToday.contains(task.id)) {
          continue;
        }

        final when = _dateWithTime(date, task.timeOfDay!);

        if (!when.isAfter(now)) {
          continue;
        }

        await NotificationService.instance.schedule(
          id: _stableId('task|${task.id}|${_dateKey(date)}'),
          title: 'Görev zamanı',
          body: task.description?.trim().isNotEmpty == true
              ? '${task.title} — ${task.description}'
              : task.title,
          dateTime: when,
          channel: ReminderChannel.task,
          payload: 'task|${task.id}',
        );

        count++;
      }
    }

    return count;
  }

  Future<int> _syncMedications({
    required _ReminderSourceData sources,
    required int remainingSlots,
  }) async {
    if (remainingSlots <= 0) {
      return 0;
    }

    final medications = sources.medications;

    final now = tz.TZDateTime.now(tz.local);
    final today = DateTime(now.year, now.month, now.day);

    var count = 0;

    for (final medication in medications) {
      if (count >= remainingSlots) {
        break;
      }

      if (!medication.isActive) {
        continue;
      }

      final schedules = sources.medicationSchedules[medication.id] ?? [];

      for (final schedule in schedules) {
        if (count >= remainingSlots) {
          break;
        }

        if (!schedule.isActive) {
          continue;
        }

        for (var offset = 0; offset < _scheduleDaysAhead; offset++) {
          if (count >= remainingSlots) {
            break;
          }

          final date = today.add(Duration(days: offset));

          if (!_dateAllowed(
            date: date,
            startDate: medication.startDate,
            endDate: medication.endDate,
            daysOfWeek: schedule.daysOfWeek,
          )) {
            continue;
          }

          final when = _dateWithTime(date, schedule.timeOfDay);

          if (!when.isAfter(now)) {
            continue;
          }

          final bodyParts = <String>[
            medication.name,
            if (medication.dosage?.trim().isNotEmpty == true)
              medication.dosage!.trim(),
            if (medication.instructions?.trim().isNotEmpty == true)
              medication.instructions!.trim(),
          ];

          await NotificationService.instance.schedule(
            id: _stableId('medication|${schedule.id}|${_dateKey(date)}'),
            title: 'İlaç zamanı',
            body: bodyParts.join(' • '),
            dateTime: when,
            channel: ReminderChannel.medication,
            payload: 'medication|${medication.id}',
          );

          count++;
        }
      }
    }

    return count;
  }

  Future<int> _syncAppointments({
    required _ReminderSourceData sources,
    required int remainingSlots,
  }) async {
    if (remainingSlots <= 0) {
      return 0;
    }

    final appointments = sources.appointments;

    final now = tz.TZDateTime.now(tz.local);

    var count = 0;

    for (final appointment in appointments) {
      if (count >= remainingSlots) {
        break;
      }

      if (appointment.status != 'scheduled') {
        continue;
      }

      final localDate = appointment.appointmentAt.toLocal();

      final appointmentTime = tz.TZDateTime(
        tz.local,
        localDate.year,
        localDate.month,
        localDate.day,
        localDate.hour,
        localDate.minute,
      );

      if (!appointmentTime.isAfter(now)) {
        continue;
      }

      final reminderMinutes = appointment.reminderMinutesBefore ?? 60;

      final reminderTime = appointmentTime.subtract(
        Duration(minutes: reminderMinutes),
      );

      final placeParts = <String>[
        if (appointment.hospitalName?.trim().isNotEmpty == true)
          appointment.hospitalName!.trim(),
        if (appointment.department?.trim().isNotEmpty == true)
          appointment.department!.trim(),
      ];

      final placeText = placeParts.isEmpty
          ? ''
          : ' • ${placeParts.join(' / ')}';

      if (reminderTime.isAfter(now) && count < remainingSlots) {
        await NotificationService.instance.schedule(
          id: _stableId('appointment-reminder|${appointment.id}'),
          title: 'Yaklaşan randevu',
          body: '${appointment.title}$placeText',
          dateTime: reminderTime,
          channel: ReminderChannel.appointment,
          payload: 'appointment|${appointment.id}',
        );

        count++;
      }

      if (count >= remainingSlots) {
        break;
      }

      await NotificationService.instance.schedule(
        id: _stableId('appointment-time|${appointment.id}'),
        title: 'Randevu zamanı',
        body: '${appointment.title}$placeText',
        dateTime: appointmentTime,
        channel: ReminderChannel.appointment,
        payload: 'appointment|${appointment.id}',
      );

      count++;
    }

    return count;
  }

  bool _dateAllowed({
    required DateTime date,
    required DateTime? startDate,
    required DateTime? endDate,
    required List<int>? daysOfWeek,
  }) {
    final current = DateTime(date.year, date.month, date.day);

    if (startDate != null) {
      final start = DateTime(startDate.year, startDate.month, startDate.day);

      if (current.isBefore(start)) {
        return false;
      }
    }

    if (endDate != null) {
      final end = DateTime(endDate.year, endDate.month, endDate.day);

      if (current.isAfter(end)) {
        return false;
      }
    }

    if (daysOfWeek != null && !daysOfWeek.contains(date.weekday - 1)) {
      return false;
    }

    return true;
  }

  tz.TZDateTime _dateWithTime(DateTime date, String time) {
    final parts = time.split(':');

    final hour = int.parse(parts[0]);
    final minute = int.parse(parts[1]);

    return tz.TZDateTime(
      tz.local,
      date.year,
      date.month,
      date.day,
      hour,
      minute,
    );
  }

  String _dateKey(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');

    return '${date.year}$month$day';
  }

  int _stableId(String value) {
    var hash = 0x811c9dc5;

    for (final code in value.codeUnits) {
      hash ^= code;
      hash = (hash * 0x01000193) & 0x7fffffff;
    }

    return hash;
  }
}
