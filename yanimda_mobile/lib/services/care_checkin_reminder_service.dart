import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'care_safety_service.dart';

/// One local, daily reminder. It never notifies a different device.
/// This is called *after* the existing medication/task/appointment sync,
/// because that sync replaces all scheduled plugin notifications.
class CareCheckinReminderService {
  CareCheckinReminderService._();
  static final CareCheckinReminderService instance =
      CareCheckinReminderService._();

  static const int reminderId = 18742003;
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();
  final CareSafetyService _safety = CareSafetyService();

  Future<void> syncFromServer() async {
    // Fetch before modifying the existing alarm. A temporary network failure
    // must not erase a previously scheduled reminder.
    final settings = await _safety.settings();
    final enabled = settings['reminder_enabled'] == true;
    final time = '${settings['reminder_time'] ?? '20:00:00'}';
    final parts = time.split(':');
    if (parts.length < 2) {
      throw StateError('Hatırlatma saati okunamadı.');
    }
    final hour = int.parse(parts[0]);
    final minute = int.parse(parts[1]);
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      throw StateError('Geçersiz hatırlatma saati.');
    }

    await _notifications.cancel(id: reminderId);
    if (!enabled) return;

    final now = tz.TZDateTime.now(tz.local);
    var next = tz.TZDateTime(
      tz.local,
      now.year,
      now.month,
      now.day,
      hour,
      minute,
    );
    if (!next.isAfter(now)) {
      next = tz.TZDateTime(
        tz.local,
        now.year,
        now.month,
        now.day + 1,
        hour,
        minute,
      );
    }

    await _notifications.zonedSchedule(
      id: reminderId,
      title: 'Yanımda - Günlük durum kontrolü',
      body: 'Yakınlarına durumunu bildirmek için “İyiyim” düğmesini kullanabilirsin.',
      scheduledDate: next,
      notificationDetails: const NotificationDetails(
        android: AndroidNotificationDetails(
          'yanimda_care_checkin',
          'Günlük durum hatırlatması',
          channelDescription:
              'Kullanıcının kendi cihazındaki İyiyim hatırlatması',
          importance: Importance.high,
          priority: Priority.high,
        ),
      ),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      matchDateTimeComponents: DateTimeComponents.time,
    );
  }
}
