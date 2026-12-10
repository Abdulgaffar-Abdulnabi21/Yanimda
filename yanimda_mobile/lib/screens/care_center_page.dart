import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../services/care_service.dart';
import 'care_patient_dashboard_page.dart';
import 'care_safety_page.dart';

class CareCenterPage extends StatefulWidget {
  const CareCenterPage({super.key});

  @override
  State<CareCenterPage> createState() => _CareCenterPageState();
}

class _CareCenterPageState extends State<CareCenterPage> {
  final CareService _service = CareService();
  late Future<_CareData> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _getData();
  }

  Future<_CareData> _getData() async {
    final result = await Future.wait<List<Map<String, dynamic>>>([
      _service.myLinks(),
      _service.myPatients(),
      _service.myCheckins(),
      _service.myRequests(),
    ]);
    return _CareData(result[0], result[1], result[2], result[3]);
  }

  Future<void> _reload() async {
    setState(() {
      _future = _getData();
    });
    try {
      await _future;
    } catch (_) {
      // The FutureBuilder displays the error and retry button.
    }
  }

  Future<void> _action(Future<void> Function() work, String success) async {
    if (_busy) return;
    setState(() {
      _busy = true;
    });
    try {
      await work();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(success)));
      await _reload();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'İşlem tamamlanamadı. Bağlantıyı ve izinleri kontrol edin.',
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  String _time(dynamic raw) {
    final parsed = DateTime.tryParse('${raw ?? ''}');
    if (parsed == null) return '-';
    final d = parsed.toLocal();
    final day = d.day.toString().padLeft(2, '0');
    final month = d.month.toString().padLeft(2, '0');
    final hour = d.hour.toString().padLeft(2, '0');
    final minute = d.minute.toString().padLeft(2, '0');
    return '$day.$month.${d.year} $hour:$minute';
  }

  Map<String, bool> _defaultPermissions() => {
    'checkins': true,
    'medications': false,
    'appointments': false,
    'tasks': false,
    'wellness': false,
    'measurements': false,
    'water': false,
  };

  static const _labels = {
    'checkins': 'Durum bildirimleri',
    'medications': 'İlaç bilgileri',
    'appointments': 'Randevular',
    'tasks': 'Görevler',
    'wellness': 'Günlük yaşam',
    'measurements': 'Sağlık ölçümleri',
    'water': 'Su tüketimi',
  };

  Future<Map<String, bool>?> _selectPermissions(
    Map<String, bool> initial,
  ) async {
    final values = Map<String, bool>.from(initial);
    return showDialog<Map<String, bool>>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, localSetState) => AlertDialog(
          title: const Text('Paylaşım izinleri'),
          content: SizedBox(
            width: double.maxFinite,
            child: ListView(
              shrinkWrap: true,
              children: [
                const Text(
                  'Yakınınız yalnızca izin verdiğiniz bilgi alanlarını görebilir. '
                  'İzinleri istediğiniz zaman değiştirebilirsiniz.',
                ),
                const SizedBox(height: 12),
                for (final entry in _labels.entries)
                  SwitchListTile(
                    value: values[entry.key] ?? false,
                    onChanged: (newValue) => localSetState(() {
                      values[entry.key] = newValue;
                    }),
                    title: Text(entry.value),
                    contentPadding: EdgeInsets.zero,
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, values),
              child: const Text('Kaydet'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _createInvitation() async {
    final permissions = await _selectPermissions(_defaultPermissions());
    if (permissions == null || !mounted) return;
    if (_busy) return;
    setState(() {
      _busy = true;
    });
    try {
      final invite = await _service.createInvitation(permissions);
      if (!mounted) return;
      final code = '${invite['code']}';
      await showDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Yakın davet kodu'),
          content: SelectableText(
            'Kod: $code\n\nBu kod bir kez kullanılabilir ve 24 saat geçerlidir. '
            'Yalnızca güvendiğiniz kişiyle özel olarak paylaşın.',
          ),
          actions: [
            TextButton.icon(
              onPressed: () async {
                await Clipboard.setData(ClipboardData(text: code));
                if (ctx.mounted) Navigator.pop(ctx);
              },
              icon: const Icon(Icons.copy),
              label: const Text('Kodu kopyala'),
            ),
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Kapat'),
            ),
          ],
        ),
      );
      if (mounted) await _reload();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(const SnackBar(content: Text('Davet oluşturulamadı.')));
      }
    } finally {
      if (mounted) {
        setState(() {
          _busy = false;
        });
      }
    }
  }

  Future<void> _acceptInvitation() async {
    String enteredCode = '';
    final code = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Yakın davetini kabul et'),
        content: TextField(
          onChanged: (value) => enteredCode = value,
          decoration: const InputDecoration(
            labelText: 'Davet kodu',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, enteredCode.trim()),
            child: const Text('Bağlan'),
          ),
        ],
      ),
    );
    if (code == null || code.isEmpty || !mounted) return;
    await _action(
      () => _service.acceptInvitation(code),
      'Yakın bağlantısı oluşturuldu.',
    );
  }

  Future<void> _sendHelp(String kind) async {
    if (kind == 'sos') {
      final yes = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('Acil yardım kaydı'),
          content: const Text(
            'Bu işlem, bağlı yakınların uygulama içindeki yardım listesine SOS '
            'kaydı ekler. SMS, anlık bildirim veya 112 acil çağrısı göndermez. '
            'Gerçek acil durumda doğrudan acil yardım hattını arayın.',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('İptal'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('SOS kaydı oluştur'),
            ),
          ],
        ),
      );
      if (yes != true || !mounted) return;
    }
    await _action(
      () => _service.requestHelp(kind),
      kind == 'sos'
          ? 'SOS kaydı oluşturuldu (anlık bildirim değildir).'
          : 'Yardım isteğiniz kaydedildi.',
    );
  }

  Future<void> _openSafetyPage() async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => const CareSafetyPage()));
    if (mounted) await _reload();
  }

  Future<void> _permissionEditor(Map<String, dynamic> link) async {
    final raw = Map<String, dynamic>.from(link['permissions'] as Map);
    final current = _defaultPermissions();
    for (final key in current.keys) {
      current[key] = raw[key] == true;
    }
    final updated = await _selectPermissions(current);
    if (updated == null || !mounted) return;
    await _action(
      () => _service.updatePermissions('${link['id']}', updated),
      'İzinler güncellendi.',
    );
  }

  Future<void> _confirmUnlink(Map<String, dynamic> link) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Bağlantıyı kaldır'),
        content: const Text(
          'Bu kişi artık bağlı yakınlarınız arasında olmayacak. Emin misiniz?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Kaldır'),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      await _action(
        () => _service.unlink('${link['id']}'),
        'Bağlantı kaldırıldı.',
      );
    }
  }

  Widget _heading(String label, IconData icon) => Padding(
    padding: const EdgeInsets.only(top: 20, bottom: 8),
    child: Row(
      children: [
        Icon(icon),
        const SizedBox(width: 10),
        Expanded(
          child: Text(
            label,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ),
      ],
    ),
  );

  Widget _myPanel(_CareData data) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Günlük durumunuzu yakınlarınıza bildirebilir, ihtiyaç halinde '
          'yardım isteği oluşturabilirsiniz.',
        ),
        if (data.links.isEmpty)
          Card(
            color: Colors.orange.shade50,
            child: const Padding(
              padding: EdgeInsets.all(14),
              child: Text(
                'Henüz bağlı yakınınız yok. Buradaki yardım ve SOS kayıtlarını '
                'sizden başka kimse göremez; acil durumda doğrudan yardım çağırın.',
              ),
            ),
          ),
        _heading('Durumumu bildir', Icons.favorite_outline),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 54),
          child: FilledButton.icon(
            onPressed: _busy
                ? null
                : () => _action(
                    () => _service.sendCheckin('good'),
                    'İyiyim bildiriminiz kaydedildi.',
                  ),
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('İyiyim'),
          ),
        ),
        const SizedBox(height: 10),
        OutlinedButton.icon(
          onPressed: _busy
              ? null
              : () => _action(
                  () => _service.sendCheckin('need_help'),
                  'Yardım ihtiyacınız kaydedildi.',
                ),
          icon: const Icon(Icons.help_outline),
          label: const Text('Yardıma ihtiyacım var'),
        ),
        if (data.checkins.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              'Son bildirim: ${_time(data.checkins.first['created_at'])}',
            ),
          ),
        _heading('İletişim ve yardım', Icons.volunteer_activism_outlined),
        OutlinedButton.icon(
          onPressed: _busy ? null : () => _sendHelp('call_me'),
          icon: const Icon(Icons.phone_callback),
          label: const Text('Beni arayın'),
        ),
        const SizedBox(height: 8),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 56),
          child: FilledButton.icon(
            style: FilledButton.styleFrom(backgroundColor: Colors.red.shade700),
            onPressed: _busy ? null : _openSafetyPage,
            icon: const Icon(Icons.emergency_outlined),
            label: const Text('ACİL DURUM VE SOS'),
          ),
        ),
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            'Bu sürüm SOS olayını yalnızca uygulamaya kaydeder. '
            'Gerçek acil yardım çağrısı yerine geçmez.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
        ),
        _heading('Bağlı yakınlarım', Icons.people_outline),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: OutlinedButton.icon(
            onPressed: _busy ? null : _createInvitation,
            icon: const Icon(Icons.person_add_alt),
            label: const Text('Yakınıma davet kodu oluştur'),
          ),
        ),
        if (data.links.isEmpty)
          const Padding(
            padding: EdgeInsets.all(16),
            child: Text('Henüz bağlı bir yakın yok.'),
          )
        else
          for (final link in data.links)
            Card(
              child: ListTile(
                leading: const Icon(Icons.person_outline),
                title: Text('${link['caregiver_name']}'),
                subtitle: const Text('Paylaşım izinlerini siz belirlersiniz.'),
                trailing: PopupMenuButton<String>(
                tooltip: 'Yakın bağlantısı seçenekleri',
                  onSelected: (selected) {
                    if (selected == 'edit') {
                      _permissionEditor(link);
                    } else {
                      _confirmUnlink(link);
                    }
                  },
                  itemBuilder: (ctx) => const [
                    PopupMenuItem(
                      value: 'edit',
                      child: Text('İzinleri düzenle'),
                    ),
                    PopupMenuItem(
                      value: 'remove',
                      child: Text('Bağlantıyı kaldır'),
                    ),
                  ],
                ),
              ),
            ),
        _heading('Yardım isteklerim', Icons.history),
        if (data.requests.isEmpty) const Text('Henüz yardım isteğiniz yok.'),
        for (final request in data.requests.take(10))
          Card(
            child: ListTile(
              title: Text(_requestLabel('${request['kind']}')),
              subtitle: Text(
                '${_time(request['created_at'])} · ${_statusLabel('${request['status']}')}',
              ),
              trailing: request['status'] != 'resolved'
                  ? TextButton(
                      onPressed: _busy
                          ? null
                          : () => _action(
                              () => _service.updateMyRequest(
                                '${request['id']}',
                                'resolved',
                              ),
                              'İstek kapatıldı.',
                            ),
                      child: const Text('Kapat'),
                    )
                  : null,
            ),
          ),
        const SizedBox(height: 36),
      ],
    );
  }

  String _requestLabel(String kind) {
    switch (kind) {
      case 'call_me':
        return 'Beni arayın';
      case 'sos':
        return 'SOS';
      default:
        return 'Yardıma ihtiyacım var';
    }
  }

  String _statusLabel(String state) {
    switch (state) {
      case 'acknowledged':
        return 'Bir yakın üstlendi';
      case 'resolved':
        return 'Kapatıldı';
      default:
        return 'Bekliyor';
    }
  }

  Widget _caregiverPanel(_CareData data) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text(
          'Bir yakının davet kodu varsa kendi hesabınızdan buraya girebilirsiniz.',
        ),
        const SizedBox(height: 12),
        ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 50),
          child: OutlinedButton.icon(
            onPressed: _busy ? null : _acceptInvitation,
            icon: const Icon(Icons.link),
            label: const Text('Davet koduyla bağlan'),
          ),
        ),
        _heading('Takip ettiğim kişiler', Icons.supervisor_account_outlined),
        if (data.patients.isEmpty)
          const Text('Henüz takip ettiğiniz bir kişi yok.'),
        for (final patient in data.patients)
          Card(
            child: ListTile(
              leading: const Icon(Icons.person_pin_outlined),
              title: Text('${patient['patient_name']}'),
              subtitle: const Text('Durum ve yardım isteklerini görüntüle'),
              trailing: const Icon(Icons.chevron_right),
              onTap: () async {
                await Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => CarePatientDashboardPage(
                      patientId: '${patient['patient_id']}',
                      patientName: '${patient['patient_name']}',
                      caregiverId: '${patient['caregiver_id']}',
                    ),
                  ),
                );
                if (mounted) await _reload();
              },
            ),
          ),
        const SizedBox(height: 16),
        const Text(
          'Bu sürümde durum kayıtları ve yardım istekleri ekranı '
          'yenilendiğinde güncellenir; uzaktan anlık bildirim yoktur.',
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Yakınlar ve Güvenlik'),
          actions: [
            IconButton(
              tooltip: 'Yenile',
              onPressed: _busy ? null : _reload,
              icon: const Icon(Icons.refresh),
            ),
          ],
          bottom: const TabBar(
            isScrollable: true,
            tabs: [
              Tab(text: 'Benim durumum'),
              Tab(text: 'Yakın takibi'),
            ],
          ),
        ),
        body: FutureBuilder<_CareData>(
          future: _future,
          builder: (ctx, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return const Center(child: CircularProgressIndicator());
            }
            if (snapshot.hasError || !snapshot.hasData) {
              return Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Yakın bilgileri alınamadı.'),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _reload,
                      child: const Text('Tekrar dene'),
                    ),
                  ],
                ),
              );
            }
            final data = snapshot.data!;
            return TabBarView(
              children: [_myPanel(data), _caregiverPanel(data)],
            );
          },
        ),
      ),
    );
  }
}

class _CareData {
  final List<Map<String, dynamic>> links;
  final List<Map<String, dynamic>> patients;
  final List<Map<String, dynamic>> checkins;
  final List<Map<String, dynamic>> requests;

  const _CareData(this.links, this.patients, this.checkins, this.requests);
}
