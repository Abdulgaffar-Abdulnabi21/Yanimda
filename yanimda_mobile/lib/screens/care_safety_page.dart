import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../services/care_service.dart';
import '../services/care_safety_service.dart';
import '../services/care_checkin_reminder_service.dart';
import '../services/notification_service.dart';
import 'care_history_page.dart';

class CareSafetyPage extends StatefulWidget {
  const CareSafetyPage({super.key});

  @override
  State<CareSafetyPage> createState() => _CareSafetyPageState();
}

class _CareSafetyPageState extends State<CareSafetyPage> {
  final CareSafetyService _service = CareSafetyService();
  final CareService _care = CareService();
  List<Map<String, dynamic>> _contacts = [];
  bool _busy = false;
  bool _loading = true;
  String? _error;
  bool _reminderEnabled = false;
  TimeOfDay _reminderTime = const TimeOfDay(hour: 20, minute: 0);

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted) {
      setState(() {
        _loading = true;
        _error = null;
      });
    }
    try {
      final values = await Future.wait<Object>([
        _service.contacts(),
        _service.settings(),
      ]);
      if (!mounted) return;
      final settings = values[1] as Map<String, dynamic>;
      final hourMinute = '${settings['reminder_time'] ?? '20:00:00'}'.split(
        ':',
      );
      setState(() {
        _contacts = values[0] as List<Map<String, dynamic>>;
        _reminderEnabled = settings['reminder_enabled'] == true;
        _reminderTime = TimeOfDay(
          hour: int.parse(hourMinute[0]),
          minute: int.parse(hourMinute[1]),
        );
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Acil durum bilgileri alınamadı. İnternet bağlantısını kontrol edin.';
        _loading = false;
      });
    }
  }

  Future<void> _action(Future<void> Function() work, String success) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await work();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(success)));
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'İşlem tamamlanamadı. İnternet veya form bilgilerini kontrol edin.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _openDialer(String phone) async {
    final uri = Uri(scheme: 'tel', path: phone);
    try {
      final opened = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (!opened && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Telefonun arama ekranı açılamadı.')),
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Bu cihazda arama uygulaması bulunamadı.'),
          ),
        );
      }
    }
  }

  Future<void> _contactForm({Map<String, dynamic>? current}) async {
    final key = GlobalKey<FormState>();
    final name = TextEditingController(text: '${current?['name'] ?? ''}');
    final phone = TextEditingController(text: '${current?['phone'] ?? ''}');
    final relation = TextEditingController(
      text: '${current?['relation'] ?? ''}',
    );
    var isPrimary = current?['is_primary'] == true;
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, localSet) => AlertDialog(
          title: Text(
            current == null ? 'Acil durum kişisi ekle' : 'Kişiyi düzenle',
          ),
          content: SizedBox(
            width: double.maxFinite,
            child: Form(
              key: key,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    TextFormField(
                      controller: name,
                      textCapitalization: TextCapitalization.words,
                      decoration: const InputDecoration(labelText: 'Ad soyad'),
                      validator: (value) => (value?.trim().length ?? 0) < 2
                          ? 'En az 2 karakter girin.'
                          : null,
                    ),
                    TextFormField(
                      controller: relation,
                      decoration: const InputDecoration(
                        labelText: 'Yakınlık (isteğe bağlı)',
                      ),
                    ),
                    TextFormField(
                      controller: phone,
                      keyboardType: TextInputType.phone,
                      decoration: const InputDecoration(
                        labelText: 'Telefon numarası',
                      ),
                      validator: (value) {
                        final cleaned = (value ?? '').replaceAll(
                          RegExp(r'[ ()-]'),
                          '',
                        );
                        return RegExp(r'^\+?[0-9]{7,15}$').hasMatch(cleaned)
                            ? null
                            : '7–15 rakamdan oluşan numara girin.';
                      },
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Öncelikli kişi'),
                      subtitle: const Text('Bir kişi öncelikli olabilir.'),
                      value: isPrimary,
                      onChanged: (value) => localSet(() => isPrimary = value),
                    ),
                  ],
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () {
                if (!key.currentState!.validate()) return;
                Navigator.pop(dialogContext, {
                  'name': name.text.trim(),
                  'phone': phone.text.trim(),
                  'relation': relation.text.trim().isEmpty
                      ? null
                      : relation.text.trim(),
                  'primary': isPrimary,
                });
              },
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    phone.dispose();
    relation.dispose();
    if (result == null || !mounted) return;
    await _action(() async {
      if (current == null) {
        await _service.addContact(
          name: '${result['name']}',
          phone: '${result['phone']}',
          relation: result['relation'] as String?,
          isPrimary: result['primary'] == true,
        );
      } else {
        await _service.editContact(
          id: '${current['id']}',
          name: '${result['name']}',
          phone: '${result['phone']}',
          relation: result['relation'] as String?,
          isPrimary: result['primary'] == true,
        );
      }
    }, current == null ? 'Kişi eklendi.' : 'Kişi güncellendi.');
  }

  Future<void> _deleteContact(Map<String, dynamic> contact) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kişiyi kaldır'),
        content: Text(
          '${contact['name']} acil durum kişilerinden kaldırılsın mı?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Kaldır'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      await _action(
        () => _service.deleteContact('${contact['id']}'),
        'Kişi kaldırıldı.',
      );
    }
  }

  Future<void> _saveReminder({bool? enabled, TimeOfDay? time}) async {
  final newEnabled = enabled ?? _reminderEnabled;
  final newTime = time ?? _reminderTime;

  await _action(
    () async {
      if (newEnabled) {
        await NotificationService.instance.initialize();

        final allowed = await NotificationService.instance
            .requestNotificationPermission();

        if (!allowed) {
          throw StateError(
            'Bildirim izni verilmedi. '
            'Telefon ayarlarından Yanımda bildirimlerini açın.',
          );
        }
      }

      await _service.updateReminder(
        enabled: newEnabled,
        hour: newTime.hour,
        minute: newTime.minute,
      );

      await CareCheckinReminderService.instance.syncFromServer();
    },
    newEnabled
        ? 'Günlük hatırlatma ayarı kaydedildi.'
        : 'Günlük hatırlatma kapatıldı.',
  );
}

  Future<void> _pickReminderTime() async {
    final value = await showTimePicker(
      context: context,
      initialTime: _reminderTime,
    );
    if (value == null || !mounted) return;
    await _saveReminder(time: value);
  }

  Future<void> _createSosRecord() async {
    final accepted = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => const _SosCountdownDialog(),
    );
    if (accepted != true || !mounted) return;
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await _care.requestHelp('sos');
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'SOS kaydı uygulamada oluşturuldu. Arama, SMS veya anlık '
            'bildirim gönderilmedi.',
          ),
        ),
      );
      await _load();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'SOS kaydı sunucuya gönderilemedi. Yakınlarınıza bildirim '
            'ulaştığını varsaymayın. Acil durumdaysanız 112’yi arayın.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Widget _title(String value, IconData icon) => Padding(
    padding: const EdgeInsets.only(top: 24, bottom: 10),
    child: Row(
      children: [
        Icon(icon, size: 27),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontSize: 21, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Acil Durum ve Kontrol')),
    // Dialer access must stay available even when the backend is offline.
    floatingActionButton: FloatingActionButton.extended(
      heroTag: 'care_emergency_112',
      tooltip: '112 arama ekranını aç. Telefon araması otomatik başlatılmaz.', 
      onPressed: () => _openDialer('112'),
      icon: const Icon(Icons.call_outlined),
      label: const Text('112 Arama'),
      backgroundColor: Colors.red.shade800,
      foregroundColor: Colors.white,
    ),
    body: _loading
        ? const Center(child: CircularProgressIndicator())
        : _error != null
        ? Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 14),
                  FilledButton(
                    onPressed: _load,
                    child: const Text('Tekrar dene'),
                  ),
                ],
              ),
            ),
          )
        : RefreshIndicator(
            onRefresh: _load,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  color: Theme.of(context).colorScheme.errorContainer,
                  child: const Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Acil bir durumda doğrudan 112’yi arayın. '
                      'Yanımda, 112’ye otomatik çağrı yapmaz ve '
                      'yakınlara anlık bildirim göndermez.',
                      style: TextStyle(fontSize: 16),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 60),
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: Colors.red.shade800,
                    ),
                    icon: const Icon(Icons.call_outlined),
                    onPressed: () => _openDialer('112'),
                    label: const Text(
                      '112 arama ekranını aç',
                      style: TextStyle(fontSize: 18),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 54),
                  child: OutlinedButton.icon(
                    icon: const Icon(Icons.notification_important_outlined),
                    onPressed: _busy ? null : _createSosRecord,
                    label: const Text('Uygulama içinde SOS kaydı oluştur'),
                  ),
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 8),
                  child: Text(
                    'SOS kaydı yalnızca uygulamanın yardım listesine eklenir. '
                    'Yakının bunu görmek için paneli açıp yenilemesi gerekir.',
                  ),
                ),
                _title('Acil durum kişilerim', Icons.people_outline),
                if (_contacts.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Henüz acil durum kişisi eklemediniz.'),
                    ),
                  ),
                for (final person in _contacts)
                  Card(
                    child: ListTile(
                      contentPadding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                      leading: Icon(
                        person['is_primary'] == true
                            ? Icons.star_rounded
                            : Icons.person_outline,
                      ),
                      title: Text(
                        '${person['name']}',
                        style: const TextStyle(fontSize: 17),
                      ),
                      subtitle: Text(
                        '${person['relation'] ?? 'Yakın'} · ${person['phone']}',
                      ),
                      trailing: PopupMenuButton<String>(
                tooltip: 'Acil durum kişisi seçenekleri',
                        onSelected: (value) {
                          if (value == 'edit') {
                            _contactForm(current: person);
                          } else {
                            _deleteContact(person);
                          }
                        },
                        itemBuilder: (context) => const [
                          PopupMenuItem(value: 'edit', child: Text('Düzenle')),
                          PopupMenuItem(value: 'delete', child: Text('Kaldır')),
                        ],
                      ),
                      onTap: () => _openDialer('${person['phone']}'),
                    ),
                  ),
                const SizedBox(height: 6),
                OutlinedButton.icon(
                  onPressed: _busy || _contacts.length >= 5
                      ? null
                      : () => _contactForm(),
                  icon: const Icon(Icons.person_add_alt_1),
                  label: const Text('Acil durum kişisi ekle (en fazla 5)'),
                ),
                _title('Günlük İyiyim hatırlatması', Icons.alarm_outlined),
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(8),
                    child: Column(
                      children: [
                        SwitchListTile.adaptive(
                          title: const Text('Her gün hatırlat'),
                          subtitle: Text(_reminderTime.format(context)),
                          value: _reminderEnabled,
                          onChanged: _busy
                              ? null
                              : (value) => _saveReminder(enabled: value),
                        ),
                        ListTile(
                          leading: const Icon(Icons.schedule),
                          title: const Text('Hatırlatma saati'),
                          subtitle: Text(_reminderTime.format(context)),
                          trailing: const Icon(Icons.edit_outlined),
                          onTap: _busy ? null : _pickReminderTime,
                        ),
                      ],
                    ),
                  ),
                ),
                const Text(
                  'Hatırlatma yalnızca bu cihazda planlanır. '
                  'Android bildirim izinlerine ve pil ayarlarına bağlı olarak geç gelebilir.',
                ),
                _title('Geçmiş', Icons.history_outlined),
                OutlinedButton.icon(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const CareHistoryPage(),
                    ),
                  ),
                  icon: const Icon(Icons.history),
                  label: const Text('Durum ve yardım geçmişini aç'),
                ),
                const SizedBox(height: 60),
              ],
            ),
          ),
  );
}

class _SosCountdownDialog extends StatefulWidget {
  const _SosCountdownDialog();

  @override
  State<_SosCountdownDialog> createState() => _SosCountdownDialogState();
}

class _SosCountdownDialogState extends State<_SosCountdownDialog> {
  int _seconds = 5;
  late final Timer _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {
        if (_seconds > 0) _seconds -= 1;
      });
    });
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('SOS kaydı oluşturulsun mu?'),
    content: Text(
      'Bu işlem 112’yi aramaz, SMS veya anlık bildirim göndermez. '
      'Yakınlar sadece uygulamayı açıp yenilediklerinde kaydı görebilir. '
      '\n\nDevam etmek için $_seconds saniye.',
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context, false),
        child: const Text('İptal'),
      ),
      FilledButton(
        onPressed: _seconds == 0 ? () => Navigator.pop(context, true) : null,
        child: Text(_seconds == 0 ? 'SOS kaydı oluştur' : '$_seconds sn'),
      ),
    ],
  );
}
