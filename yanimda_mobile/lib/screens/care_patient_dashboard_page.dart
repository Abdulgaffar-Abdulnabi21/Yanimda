import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../services/care_service.dart';
import 'care_history_page.dart';

/// The server checks the currently active care link and grants each data category
/// independently. Do not load patient information from ordinary /today endpoints.
class CarePatientDashboardPage extends StatefulWidget {
  final String patientId;
  final String patientName;
  final String caregiverId;

  const CarePatientDashboardPage({
    super.key,
    required this.patientId,
    required this.patientName,
    required this.caregiverId,
  });

  @override
  State<CarePatientDashboardPage> createState() =>
      _CarePatientDashboardPageState();
}

class _CarePatientDashboardPageState extends State<CarePatientDashboardPage> {
  final ApiClient _api = ApiClient();
  final CareService _care = CareService();
  late Future<Map<String, dynamic>> _future;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() async {
    final response = await _api.dio.get(
      '/care/assigned/${widget.patientId}/dashboard',
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> _refresh() async {
    setState(() {
      _future = _load();
    });
    try {
      await _future;
    } catch (_) {
      // FutureBuilder provides a visible retry action.
    }
  }

  Future<void> _updateRequest(String id, String status) async {
    if (_busy) return;
    setState(() {
      _busy = true;
    });
    try {
      await _care.updatePatientRequest(widget.patientId, id, status);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            status == 'acknowledged'
                ? 'Yardım isteğini üstlendiniz.'
                : 'Yardım isteği kapatıldı.',
          ),
        ),
      );
      await _refresh();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'İşlem yapılamadı. İstek başka bir yakın tarafından '
            'üstlenilmiş veya bağlantı kaldırılmış olabilir.',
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

  String _dateTime(dynamic value) {
    final parsed = DateTime.tryParse('${value ?? ''}');
    if (parsed == null) return '-';
    final local = parsed.toLocal();
    String two(int x) => x.toString().padLeft(2, '0');
    return '${two(local.day)}.${two(local.month)}.${local.year} '
        '${two(local.hour)}:${two(local.minute)}';
  }

  List<Map<String, dynamic>> _list(dynamic value) {
    if (value is! List) return [];
    return value.map((item) => Map<String, dynamic>.from(item as Map)).toList();
  }

  Widget _header(String name, IconData icon) => Padding(
    padding: const EdgeInsets.only(top: 22, bottom: 8),
    child: Row(
      children: [
        Icon(icon, size: 26),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            name,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );

  Widget _message(String message) => Card(
    child: Padding(
      padding: const EdgeInsets.all(16),
      child: Text(message, style: const TextStyle(fontSize: 16)),
    ),
  );

  Widget _row(
    String title, {
    String? subtitle,
    IconData icon = Icons.info_outline,
  }) => Card(
    child: ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      leading: Icon(icon, size: 26),
      title: Text(title, style: const TextStyle(fontSize: 16)),
      subtitle: subtitle == null ? null : Text(subtitle),
    ),
  );

  String _requestKind(String value) => switch (value) {
    'sos' => 'SOS kaydı',
    'call_me' => 'Aranmak istiyor',
    _ => 'Yardım istiyor',
  };

  String _requestStatus(String value) => switch (value) {
    'acknowledged' => 'Üstlenildi',
    'resolved' => 'Kapatıldı',
    _ => 'Bekliyor',
  };

  String _taskStatus(String value) => switch (value) {
    'completed' => 'Tamamlandı',
    'skipped' => 'Atlandı',
    _ => 'Bekliyor',
  };

  Widget _content(Map<String, dynamic> data) {
    final permissions = Map<String, dynamic>.from(data['permissions'] as Map);
    final checkin = data['checkin'] == null
        ? null
        : Map<String, dynamic>.from(data['checkin'] as Map);
    final requests = _list(data['requests']);
    final medications = _list(data['medications']);
    final tasks = _list(data['tasks']);
    final appointments = _list(data['appointments']);
    final measurements = _list(data['measurements']);
    final water = data['water'] == null
        ? null
        : Map<String, dynamic>.from(data['water'] as Map);
    final wellness = data['wellness'] == null
        ? null
        : Map<String, dynamic>.from(data['wellness'] as Map);

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          _message(
            'Bilgiler ${_dateTime(data['as_of'])} tarihinde yenilendi. '
            'Paylaşımı takip edilen kişi yönetir. Bu ekran anlık alarm sistemi değildir.',
          ),
          _header('Son durum', Icons.favorite_outline),
          if (permissions['checkins'] != true)
            _message('Durum bildirimlerini görme izniniz yok.')
          else if (checkin == null)
            _message('Henüz durum bildirimi yapılmadı.')
          else
            _row(
              checkin['status'] == 'good'
                  ? 'İyiyim bildirimi'
                  : 'Yardıma ihtiyacı var',
              subtitle:
                  '${_dateTime(checkin['created_at'])}'
                  '${checkin['note'] == null ? '' : ' · ${checkin['note']}'}',
              icon: checkin['status'] == 'good'
                  ? Icons.check_circle_outline
                  : Icons.priority_high,
            ),
          _header('Yardım talepleri', Icons.volunteer_activism_outlined),
          if (requests.isEmpty) _message('Yardım talebi bulunmuyor.'),
          for (final request in requests)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _requestKind('${request['kind']}'),
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: request['kind'] == 'sos'
                            ? Colors.red.shade800
                            : null,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${_requestStatus('${request['status']}')} · '
                      '${_dateTime(request['created_at'])}',
                    ),
                    if ('${request['note'] ?? ''}'.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 6),
                        child: Text('${request['note']}'),
                      ),
                    if (request['status'] == 'open')
                      TextButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _updateRequest(
                                '${request['id']}',
                                'acknowledged',
                              ),
                        icon: const Icon(Icons.handshake_outlined),
                        label: const Text('Talebi üstlen'),
                      ),
                    if (request['status'] == 'acknowledged' &&
                        '${request['acknowledged_by']}' == widget.caregiverId)
                      TextButton.icon(
                        onPressed: _busy
                            ? null
                            : () => _updateRequest(
                                '${request['id']}',
                                'resolved',
                              ),
                        icon: const Icon(Icons.done_all),
                        label: const Text('Çözüldü olarak işaretle'),
                      ),
                  ],
                ),
              ),
            ),
          const Padding(
            padding: EdgeInsets.only(top: 6),
            child: Text(
              'SOS kaydı yalnızca uygulama içindedir; 112 araması, '
              'SMS veya otomatik uzaktan bildirim anlamına gelmez.',
            ),
          ),
          _header('İlaç planı', Icons.medication_outlined),
          if (data['medications'] == null)
            _message('İlaç bilgileri paylaşılmıyor.')
          else if (medications.isEmpty)
            _message('Bugün için aktif ilaç saati yok.')
          else ...[
            _message(
              'Bu bölüm kullanım saatlerini gösterir; ilacın '
              'alındığını veya atlandığını doğrulamaz.',
            ),
            for (final item in medications)
              _row(
                '${item['time']} · ${item['name']}',
                subtitle: '${item['dosage'] ?? 'Doz notu yok'}',
                icon: Icons.medication_outlined,
              ),
          ],
          _header('Günlük görevler', Icons.checklist_outlined),
          if (data['tasks'] == null)
            _message('Görev bilgileri paylaşılmıyor.')
          else if (tasks.isEmpty)
            _message('Bugün için görev bulunmuyor.')
          else
            for (final item in tasks)
              _row(
                '${item['time'] ?? 'Saat yok'} · ${item['title']}',
                subtitle: _taskStatus('${item['status']}'),
                icon: Icons.task_alt,
              ),
          _header('Yaklaşan randevular', Icons.calendar_month_outlined),
          if (data['appointments'] == null)
            _message('Randevu bilgileri paylaşılmıyor.')
          else if (appointments.isEmpty)
            _message('Yaklaşan randevu bulunmuyor.')
          else
            for (final item in appointments)
              _row(
                '${item['title']}',
                subtitle:
                    '${_dateTime(item['appointment_at'])}'
                    '${item['hospital_name'] == null ? '' : ' · ${item['hospital_name']}'}',
                icon: Icons.local_hospital_outlined,
              ),
          _header('Su tüketimi', Icons.water_drop_outlined),
          if (water == null)
            _message('Su bilgileri paylaşılmıyor.')
          else
            _row(
              '${water['total_ml']} ml',
              subtitle: 'Bugünkü kayıtlı su miktarı',
              icon: Icons.water_drop_outlined,
            ),
          _header('Günlük yaşam', Icons.directions_walk_outlined),
          if (wellness == null)
            _message('Günlük yaşam bilgileri paylaşılmıyor.')
          else
            _row(
              '${wellness['meal_count']} öğün · '
              '${wellness['activity_minutes']} dk aktivite',
              subtitle:
                  '${wellness['journal_count']} günlük notu'
                  '${wellness['latest_mood'] == null ? '' : ' · Son ruh hâli: ${wellness['latest_mood']}'}',
              icon: Icons.favorite_border,
            ),
          _header('Sağlık ölçümleri', Icons.monitor_heart_outlined),
          if (data['measurements'] == null)
            _message('Ölçümler paylaşılmıyor.')
          else if (measurements.isEmpty)
            _message('Kayıtlı ölçüm bulunmuyor.')
          else
            for (final item in measurements)
              _row(
                _dateTime(item['recorded_at']),
                subtitle: [
                  if (item['systolic'] != null && item['diastolic'] != null)
                    'Tansiyon ${item['systolic']}/${item['diastolic']} mmHg',
                  if (item['pulse'] != null) 'Nabız ${item['pulse']}/dk',
                  if (item['weight_kg'] != null) 'Kilo ${item['weight_kg']} kg',
                ].join(' · '),
                icon: Icons.monitor_heart_outlined,
              ),
          const SizedBox(height: 16),
          const Text(
            'Gösterilen ölçümler kayıt amaçlıdır; '
            'tıbbi yorum veya acil durum değerlendirmesi yapılmaz.',
          ),
          const SizedBox(height: 60),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.patientName),
      actions: [
        IconButton(
          icon: const Icon(Icons.history),
          tooltip: 'Durum geçmişi',
          onPressed: () => Navigator.of(context).push(
            MaterialPageRoute<void>(
              builder: (_) => CareHistoryPage(
                patientId: widget.patientId,
                patientName: widget.patientName,
                caregiverId: widget.caregiverId,
              ),
            ),
          ),
        ),
        IconButton(
          icon: const Icon(Icons.refresh),
          tooltip: 'Yenile',
          onPressed: _refresh,
        ),
      ],
    ),
    body: FutureBuilder<Map<String, dynamic>>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'Yakın bilgileri alınamadı. Bağlantı kaldırılmış '
                    'veya izinler değişmiş olabilir.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Tekrar dene'),
                  ),
                ],
              ),
            ),
          );
        }
        return _content(snapshot.data!);
      },
    ),
  );
}
