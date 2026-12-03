import 'package:flutter/material.dart';

import '../services/care_service.dart';

/// Shows records from existing owner/caregiver APIs. The server applies all
/// caregiver permissions on every request; no private contact book is shared.
class CareHistoryPage extends StatefulWidget {
  final String? patientId;
  final String? patientName;
  final String? caregiverId;

  const CareHistoryPage({
    super.key,
    this.patientId,
    this.patientName,
    this.caregiverId,
  });

  @override
  State<CareHistoryPage> createState() => _CareHistoryPageState();
}

class _HistoryData {
  final List<Map<String, dynamic>> checkins;
  final List<Map<String, dynamic>> requests;
  final bool checkinAccessDenied;

  const _HistoryData(this.checkins, this.requests, this.checkinAccessDenied);
}

class _CareHistoryPageState extends State<CareHistoryPage> {
  final CareService _care = CareService();
  late Future<_HistoryData> _future;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<_HistoryData> _load() async {
    final patient = widget.patientId;
    final requests = patient == null
        ? await _care.myRequests()
        : await _care.patientRequests(patient);
    try {
      final checkins = patient == null
          ? await _care.myCheckins()
          : await _care.patientCheckins(patient);
      return _HistoryData(checkins, requests, false);
    } catch (_) {
      if (patient != null) {
        return _HistoryData([], requests, true);
      }
      rethrow;
    }
  }

  Future<void> _refresh() async {
    setState(() {
      _future = _load();
    });
    try {
      await _future;
    } catch (_) {
      // The FutureBuilder displays errors and a retry button.
    }
  }

  String _when(dynamic raw) {
    final date = DateTime.tryParse('${raw ?? ''}')?.toLocal();
    if (date == null) return '-';
    String two(int value) => value.toString().padLeft(2, '0');
    return '${two(date.day)}.${two(date.month)}.${date.year} '
        '${two(date.hour)}:${two(date.minute)}';
  }

  String _kind(String kind) => switch (kind) {
    'sos' => 'SOS kaydı',
    'call_me' => 'Aranmak istiyor',
    _ => 'Yardım talebi',
  };

  String _state(String state) => switch (state) {
    'acknowledged' => 'Bir yakın üstlendi',
    'resolved' => 'Kapatıldı',
    _ => 'Bekliyor',
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        widget.patientName == null
            ? 'Durum geçmişim'
            : '${widget.patientName} - Geçmiş',
      ),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh),
          tooltip: 'Yenile',
          onPressed: _refresh,
        ),
      ],
    ),
    body: FutureBuilder<_HistoryData>(
      future: _future,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        if (snapshot.hasError || !snapshot.hasData) {
          return Center(
            child: FilledButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Geçmiş alınamadı, yeniden dene'),
            ),
          );
        }
        final data = snapshot.data!;
        return RefreshIndicator(
          onRefresh: _refresh,
          child: ListView(
            padding: const EdgeInsets.all(16),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              Text(
                'Son durum bildirimleri',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              if (data.checkinAccessDenied)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text(
                      'Durum kayıtları paylaşılmıyor veya erişim kaldırıldı.',
                    ),
                  ),
                )
              else if (data.checkins.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Henüz durum bildirimi yok.'),
                  ),
                ),
              for (final item in data.checkins)
                Card(
                  child: ListTile(
                    leading: Icon(
                      item['status'] == 'good'
                          ? Icons.check_circle_outline
                          : Icons.help_outline,
                    ),
                    title: Text(
                      item['status'] == 'good'
                          ? 'İyiyim'
                          : 'Yardıma ihtiyacım var',
                    ),
                    subtitle: Text(
                      '${_when(item['created_at'])}'
                      '${item['note'] == null ? '' : ' · ${item['note']}'}',
                    ),
                  ),
                ),
              const SizedBox(height: 22),
              Text(
                'Yardım talepleri',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 8),
              if (data.requests.isEmpty)
                const Card(
                  child: Padding(
                    padding: EdgeInsets.all(16),
                    child: Text('Henüz yardım talebi yok.'),
                  ),
                ),
              for (final item in data.requests)
                Card(
                  child: ListTile(
                    leading: Icon(
                      item['kind'] == 'sos'
                          ? Icons.priority_high
                          : Icons.volunteer_activism_outlined,
                      color: item['kind'] == 'sos' ? Colors.red.shade700 : null,
                    ),
                    title: Text(_kind('${item['kind']}')),
                    subtitle: Text(
                      '${_when(item['created_at'])} · '
                      '${_state('${item['status']}')}'
                      '${item['note'] == null ? '' : ' · ${item['note']}'}',
                    ),
                    isThreeLine: item['note'] != null,
                  ),
                ),
              const SizedBox(height: 20),
              const Text(
                'Bu ekran uygulama içindeki kayıtları gösterir; '
                'acil çağrı veya anlık bildirim geçmişi değildir.',
              ),
              const SizedBox(height: 50),
            ],
          ),
        );
      },
    ),
  );
}
