import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

import 'notification_service.dart';

/// Local, opt-in reminders only. Not medical hydration advice.
class WaterReminderService {
  WaterReminderService._();
  static final instance = WaterReminderService._();
  static const _enabledKey = 'water_reminder_enabled_v1';
  static const _hourKey = 'water_reminder_hour_v1';
  static const _minuteKey = 'water_reminder_minute_v1';

  Future<({bool enabled, int hour, int minute})> load() async {
    final prefs = await SharedPreferences.getInstance();
    return (enabled: prefs.getBool(_enabledKey) ?? false,
        hour: prefs.getInt(_hourKey) ?? 12,
        minute: prefs.getInt(_minuteKey) ?? 0);
  }

  Future<void> configure({required bool enabled,required int hour,required int minute}) async {
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      throw ArgumentError('Geçersiz saat');
    }
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_enabledKey, enabled);
    await prefs.setInt(_hourKey, hour);
    await prefs.setInt(_minuteKey, minute);
    await sync();
  }

  Future<void> sync() async {
    final prefs = await load();
    await NotificationService.instance.cancelWaterReminders();
    if (!prefs.enabled) return;
    await NotificationService.instance.initialize();
    final now = tz.TZDateTime.now(tz.local);
    for (var day = 0; day < 30; day++) {
      final date = tz.TZDateTime(tz.local,now.year,now.month,now.day+day,
          prefs.hour,prefs.minute);
      if (!date.isAfter(now)) continue;
      await NotificationService.instance.schedule(
        id: 730000 + day,
        title: 'Su hatırlatması',
        body: 'Su içmeyi hatırlamak için ayarladığınız saat geldi.',
        dateTime: date,
        channel: ReminderChannel.water,
        payload: 'water|reminder',
      );
    }
  }
}
