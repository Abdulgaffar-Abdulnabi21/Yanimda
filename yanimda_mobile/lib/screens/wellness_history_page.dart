import 'package:flutter/material.dart';

import '../models/wellness_models.dart';
import '../services/wellness_service.dart';
import 'wellness_page.dart';

class WellnessHistoryPage extends StatefulWidget {
  const WellnessHistoryPage({super.key});

  @override
  State<WellnessHistoryPage> createState() => _WellnessHistoryPageState();
}

class _WellnessHistoryPageState extends State<WellnessHistoryPage> {
  final WellnessService _service = WellnessService();
  late Future<WellnessHistory> _future;

  @override
  void initState() {
    super.initState();
    _future = _service.getHistory();
  }

  void _reload() {
    setState(() {
      _future = _service.getHistory();
    });
  }

  String _dateText(DateTime date) {
    return '${date.day.toString().padLeft(2, '0')}.'
        '${date.month.toString().padLeft(2, '0')}.${date.year}';
  }

  Future<void> _openDay(DateTime date) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(builder: (_) => WellnessPage(initialDay: date)),
    );
    if (mounted) _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Son 7 Gün'),
        actions: [
          IconButton(
            onPressed: _reload,
            tooltip: 'Yenile',
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: FutureBuilder<WellnessHistory>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Geçmiş kayıtları yüklenemedi.'),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _reload,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Tekrar Dene'),
                  ),
                ],
              ),
            );
          }

          final history = snapshot.data!;
          final days = history.days;
          final totalMinutes = days.fold<int>(
            0,
            (sum, day) => sum + day.activityTotalMinutes,
          );

          return RefreshIndicator(
            onRefresh: () async {
              _reload();
              await _future;
            },
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Haftalık Kayıt Özeti',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '${_dateText(history.startDate)} – '
                          '${_dateText(history.endDate)}',
                        ),
                        const SizedBox(height: 8),
                        Text(
                          '$totalMinutes dakika kayıtlı aktivite',
                          style: const TextStyle(fontSize: 17),
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Bu bilgiler kişisel kayıt özetidir; '
                          'sağlık değerlendirmesi değildir.',
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                for (final day in days)
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: ListTile(
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 20,
                        vertical: 14,
                      ),
                      leading: CircleAvatar(
                        child: Text(
                          '${day.date.day}',
                          style: const TextStyle(fontSize: 18),
                        ),
                      ),
                      title: Text(
                        _dateText(day.date),
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      subtitle: Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          day.hasEntries
                              ? '${day.mealCount} öğün  ·  '
                                    '${day.activityTotalMinutes} dk aktivite  ·  '
                                    '${day.journalCount} günlük  ·  '
                                    '${day.vitalCount} ölçüm'
                              : 'Bu gün için kayıt yok',
                          style: const TextStyle(fontSize: 16),
                        ),
                      ),
                      trailing: const Icon(Icons.chevron_right),
                      onTap: () => _openDay(day.date),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }
}
