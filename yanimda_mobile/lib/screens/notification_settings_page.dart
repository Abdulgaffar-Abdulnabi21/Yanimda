import 'package:flutter/material.dart';
import 'package:timezone/timezone.dart' as tz;

import '../services/notification_service.dart';
import '../services/reminder_preferences.dart';
import '../services/reminder_sync_service.dart';

class NotificationSettingsPage extends StatefulWidget {
  const NotificationSettingsPage({super.key});

  @override
  State<NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage> {
  ReminderSettings? _settings;
  String? _loadError;

  bool _notificationsEnabled = false;
  bool _exactAlarmEnabled = false;
  bool _busy = false;

  int _pendingCount = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    String step = 'Hatırlatma ayarlarını okuma';

    try {
      final settings = await ReminderPreferences.load().timeout(
        const Duration(seconds: 10),
      );

      if (!mounted) return;

      setState(() {
        _settings = settings;
        _loadError = null;
      });

      step = 'Bildirim servisini başlatma';

      await NotificationService.instance.initialize().timeout(
        const Duration(seconds: 10),
      );

      step = 'Bildirim iznini kontrol etme';

      final notificationsEnabled = await NotificationService.instance
          .notificationsEnabled()
          .timeout(const Duration(seconds: 10));

      step = 'Kesin alarm iznini kontrol etme';

      final exactEnabled = await NotificationService.instance
          .exactAlarmEnabled()
          .timeout(const Duration(seconds: 10));

      step = 'Planlanmış bildirimleri sayma';

      final pending = await NotificationService.instance.pendingCount().timeout(
        const Duration(seconds: 10),
      );

      if (!mounted) return;

      setState(() {
        _notificationsEnabled = notificationsEnabled;
        _exactAlarmEnabled = exactEnabled;
        _pendingCount = pending;
        _loadError = null;
      });
    } catch (error) {
      debugPrint('Hatırlatmalar hatası ($step): $error');

      if (!mounted) return;

      setState(() {
        _loadError = '$step sırasında hata oluştu: $error';
      });
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
    });

    try {
      await action();
      await ReminderSyncService.instance.syncAll();
      await _load();
    } catch (error) {
      debugPrint('Hatırlatma işlemi hatası: $error');

      if (mounted) {
        setState(() {
          _loadError = 'Hatırlatma işlemi başarısız: $error';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _requestNotificationPermission() async {
    setState(() {
      _busy = true;
    });

    try {
      await NotificationService.instance.requestNotificationPermission();
      await ReminderSyncService.instance.syncAll();
      await _load();
    } catch (error) {
      debugPrint('Bildirim izni hatası: $error');

      if (mounted) {
        setState(() {
          _loadError = 'Bildirim izni kontrol edilemedi: $error';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _requestExactAlarmPermission() async {
    setState(() {
      _busy = true;
    });

    try {
      await NotificationService.instance.requestExactAlarmPermission();
      await ReminderSyncService.instance.syncAll();
      await _load();
    } catch (error) {
      debugPrint('Kesin zamanlama izni hatası: $error');

      if (mounted) {
        setState(() {
          _loadError = 'Kesin zamanlama izni kontrol edilemedi: $error';
        });
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _testNotification() async {
    setState(() => _busy = true);
    try {
      await NotificationService.instance.requestNotificationPermission();
      await NotificationService.instance.initialize();
      final when = tz.TZDateTime.now(tz.local).add(const Duration(seconds: 60));
      await NotificationService.instance.schedule(
        id: 930001,
        title: 'Yanımda test bildirimi',
        body: 'Bildirim testi. Görev ve ilaç hatırlatmaları da bu sistemle çalışır.',
        dateTime: when,
        channel: ReminderChannel.task,
        payload: 'test|notification',
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Test bildirimi 1 dakika sonrasına planlandı. Telefonu kilitleyip kontrol edin.')),
      );
      }
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Test planlanamadı: $error')),
      );
      }
    } finally { if (mounted) setState(() => _busy = false); }
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings;

    return Scaffold(
      appBar: AppBar(title: const Text('Hatırlatmalar')),
      body: settings == null
          ? Center(
              child: _loadError == null
                  ? const CircularProgressIndicator()
                  : Padding(
                      padding: const EdgeInsets.all(20),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.error_outline,
                            color: Colors.red,
                            size: 40,
                          ),
                          const SizedBox(height: 16),
                          Text(_loadError!, textAlign: TextAlign.center),
                          const SizedBox(height: 16),
                          FilledButton(
                            onPressed: _load,
                            child: const Text('Tekrar Dene'),
                          ),
                        ],
                      ),
                    ),
            )
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_loadError != null) ...[
                    Card(
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Row(
                              children: [
                                Icon(Icons.error_outline, color: Colors.red),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Bildirim sistemi hatası',
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      color: Colors.red,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Text(_loadError!),
                            const SizedBox(height: 12),
                            TextButton.icon(
                              onPressed: _busy ? null : _load,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Tekrar Dene'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                  ],

                  Card(
                    child: Column(
                      children: [
                        SwitchListTile(
                          title: const Text('Hatırlatmalar'),
                          subtitle: const Text(
                            'Yanımda bildirimlerini aç veya kapat.',
                          ),
                          value: settings.enabled,
                          onChanged: _busy
                              ? null
                              : (value) {
                                  _run(() async {
                                    await ReminderPreferences.setEnabled(value);

                                    if (value) {
                                      await NotificationService.instance
                                          .requestNotificationPermission();
                                    }
                                  });
                                },
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  Card(
                    child: Column(
                      children: [
                        SwitchListTile(
                          title: const Text('İlaç hatırlatmaları'),
                          value: settings.medicationsEnabled,
                          onChanged: !settings.enabled || _busy
                              ? null
                              : (value) {
                                  _run(() async {
                                    await ReminderPreferences.setMedicationsEnabled(
                                      value,
                                    );
                                  });
                                },
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          title: const Text('Görev hatırlatmaları'),
                          value: settings.tasksEnabled,
                          onChanged: !settings.enabled || _busy
                              ? null
                              : (value) {
                                  _run(() async {
                                    await ReminderPreferences.setTasksEnabled(
                                      value,
                                    );
                                  });
                                },
                        ),
                        const Divider(height: 1),
                        SwitchListTile(
                          title: const Text('Randevu hatırlatmaları'),
                          value: settings.appointmentsEnabled,
                          onChanged: !settings.enabled || _busy
                              ? null
                              : (value) {
                                  _run(() async {
                                    await ReminderPreferences.setAppointmentsEnabled(
                                      value,
                                    );
                                  });
                                },
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),

                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Sistem durumu',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),

                          const SizedBox(height: 12),

                          Text(
                            'Bildirim izni: '
                            '${_loadError != null
                                ? "Kontrol edilemedi"
                                : _notificationsEnabled
                                ? "Açık"
                                : "Kapalı"}',
                          ),

                          const SizedBox(height: 8),

                          Text(
                            'Kesin zamanlama: '
                            '${_loadError != null
                                ? "Kontrol edilemedi"
                                : _exactAlarmEnabled
                                ? "Açık"
                                : "Kapalı"}',
                          ),

                          const SizedBox(height: 8),

                          Text(
                            'Planlanmış bildirim: '
                            '${_loadError != null ? "Kontrol edilemedi" : _pendingCount}',
                          ),

                          if (!_exactAlarmEnabled && _loadError == null) ...[
                            const SizedBox(height: 12),
                            const Text(
                              'Kesin zamanlama izni kapalıysa '
                              'Yanımda yaklaşık zamanlı Android '
                              'alarmlarını kullanmaya devam eder.',
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),

                  FilledButton.icon(
                    onPressed: _busy ? null : _requestNotificationPermission,
                    icon: const Icon(Icons.notifications_active),
                    label: const Text('Bildirim İznini Aç'),
                  ),

                  const SizedBox(height: 10),

                  OutlinedButton.icon(
                    onPressed: _busy ? null : _requestExactAlarmPermission,
                    icon: const Icon(Icons.alarm),
                    label: const Text('Kesin Zamanlama İznini Aç'),
                  ),

                  const SizedBox(height: 10),

                  OutlinedButton.icon(
                    onPressed: _busy ? null : _testNotification,
                    icon: const Icon(Icons.notification_add_outlined),
                    label: const Text('1 Dakika Sonra Test Bildirimi'),
                  ),

                  const SizedBox(height: 10),

                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () {
                            _run(() async {});
                          },
                    icon: const Icon(Icons.sync),
                    label: const Text('Hatırlatmaları Yeniden Eşitle'),
                  ),

                  if (_busy) ...[
                    const SizedBox(height: 20),
                    const Center(child: CircularProgressIndicator()),
                  ],
                ],
              ),
            ),
    );
  }
}
