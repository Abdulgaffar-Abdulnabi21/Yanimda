import 'package:flutter/material.dart';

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
    final settings = await ReminderPreferences.load();

    final notificationsEnabled = await NotificationService.instance
        .notificationsEnabled();

    final exactEnabled = await NotificationService.instance.exactAlarmEnabled();

    final pending = await NotificationService.instance.pendingCount();

    if (!mounted) {
      return;
    }

    setState(() {
      _settings = settings;
      _notificationsEnabled = notificationsEnabled;
      _exactAlarmEnabled = exactEnabled;
      _pendingCount = pending;
    });
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() {
      _busy = true;
    });

    try {
      await action();
      await ReminderSyncService.instance.syncAll();
      await _load();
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
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = _settings;

    return Scaffold(
      appBar: AppBar(title: const Text('Hatırlatmalar')),
      body: settings == null
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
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
                            '${_notificationsEnabled ? 'Açık' : 'Kapalı'}',
                          ),

                          const SizedBox(height: 8),

                          Text(
                            'Kesin zamanlama: '
                            '${_exactAlarmEnabled ? 'Açık' : 'Kapalı'}',
                          ),

                          const SizedBox(height: 8),

                          Text('Planlanmış bildirim: $_pendingCount'),

                          if (!_exactAlarmEnabled) ...[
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
