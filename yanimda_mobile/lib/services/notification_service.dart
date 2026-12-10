import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import 'navigation_service.dart';

enum ReminderChannel { medication, task, appointment, water }

class NotificationService {
  NotificationService._();

  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;

  Future<void> initialize() async {
    if (_initialized) {
      return;
    }

    tz_data.initializeTimeZones();

    try {
      final timezone = await FlutterTimezone.getLocalTimezone();

      tz.setLocalLocation(tz.getLocation(timezone.identifier));
    } catch (_) {
      // Android tarafında flutter_timezone normalde timezone'u sağlayacaktır.
      // Herhangi bir hata olması halinde uygulamanın açılması engellenmez.
    }

    const androidSettings = AndroidInitializationSettings(
      '@mipmap/ic_launcher',
    );

    const initializationSettings = InitializationSettings(
      android: androidSettings,
    );

    await _plugin.initialize(
      settings: initializationSettings,
      onDidReceiveNotificationResponse: (response) {
        NavigationService.instance.openFromPayload(response.payload);
      },
    );

    final launchDetails = await _plugin.getNotificationAppLaunchDetails();

    if (launchDetails?.didNotificationLaunchApp == true) {
      NavigationService.instance.openFromPayload(
        launchDetails?.notificationResponse?.payload,
      );
    }

    _initialized = true;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android {
    return _plugin
        .resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin
        >();
  }

  Future<bool> requestNotificationPermission() async {
    final result = await _android?.requestNotificationsPermission();

    return result ?? true;
  }

  Future<bool> notificationsEnabled() async {
    final result = await _android?.areNotificationsEnabled();

    return result ?? true;
  }

  Future<bool> requestExactAlarmPermission() async {
    final result = await _android?.requestExactAlarmsPermission();

    return result ?? false;
  }

  Future<bool> exactAlarmEnabled() async {
    final result = await _android?.canScheduleExactNotifications();

    return result ?? false;
  }

  Future<AndroidScheduleMode> _scheduleMode() async {
    final exact = await exactAlarmEnabled();

    if (exact) {
      return AndroidScheduleMode.exactAllowWhileIdle;
    }

    return AndroidScheduleMode.inexactAllowWhileIdle;
  }

  NotificationDetails _details(ReminderChannel channel) {
    switch (channel) {
      case ReminderChannel.water:
        return const NotificationDetails(android: AndroidNotificationDetails(
          'yanimda_water','Su Hatırlatmaları',
          channelDescription: 'Kullanıcının seçtiği saatte su hatırlatmaları',
          importance: Importance.defaultImportance,priority: Priority.defaultPriority,
        ));
      case ReminderChannel.medication:
        return const NotificationDetails(
          android: AndroidNotificationDetails(
            'yanimda_medications',
            'İlaç Hatırlatmaları',
            channelDescription: 'İlaç saatleri için hatırlatmalar',
            importance: Importance.high,
            priority: Priority.high,
          ),
        );

      case ReminderChannel.task:
        return const NotificationDetails(
          android: AndroidNotificationDetails(
            'yanimda_tasks',
            'Görev Hatırlatmaları',
            channelDescription: 'Günlük görevler için hatırlatmalar',
            importance: Importance.high,
            priority: Priority.high,
          ),
        );

      case ReminderChannel.appointment:
        return const NotificationDetails(
          android: AndroidNotificationDetails(
            'yanimda_appointments',
            'Randevu Hatırlatmaları',
            channelDescription: 'Yaklaşan randevular için hatırlatmalar',
            importance: Importance.high,
            priority: Priority.high,
          ),
        );
    }
  }

  Future<void> schedule({
    required int id,
    required String title,
    required String body,
    required tz.TZDateTime dateTime,
    required ReminderChannel channel,
    required String payload,
  }) async {
    await initialize();

    final now = tz.TZDateTime.now(tz.local);

    if (!dateTime.isAfter(now)) {
      return;
    }

    await _plugin.zonedSchedule(
      id: id,
      title: title,
      body: body,
      scheduledDate: dateTime,
      notificationDetails: _details(channel),
      androidScheduleMode: await _scheduleMode(),
      payload: payload,
    );
  }

  /// Cancel only medication/task/appointment notifications managed by
  /// ReminderSyncService. Never erase independent daily check-in reminders.
  Future<void> cancelManagedReminders() async {
    await initialize();
    final pending = await _plugin.pendingNotificationRequests();
    for (final reminder in pending) {
      final payload = reminder.payload ?? '';
      if (payload.startsWith('medication|') ||
          payload.startsWith('task|') ||
          payload.startsWith('appointment|')) {
        await _plugin.cancel(id: reminder.id);
      }
    }
  }

  Future<void> cancelWaterReminders() async {
    await initialize();
    final pending = await _plugin.pendingNotificationRequests();
    for (final reminder in pending) {
      if ((reminder.payload ?? '').startsWith('water|')) {
        await _plugin.cancel(id: reminder.id);
      }
    }
  }

  Future<void> cancelAllPending() async {
    await initialize();
    await _plugin.cancelAllPendingNotifications();
  }

  Future<int> pendingCount() async {
    await initialize();

    final requests = await _plugin.pendingNotificationRequests();

    return requests.length;
  }
}
