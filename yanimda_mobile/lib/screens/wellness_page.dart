import 'package:flutter/material.dart';

import '../models/wellness_models.dart';
import '../services/wellness_service.dart';
import 'wellness_form_page.dart';
import 'wellness_history_page.dart';

class WellnessPage extends StatefulWidget {
  final DateTime? initialDay;

  const WellnessPage({super.key, this.initialDay});

  @override
  State<WellnessPage> createState() => _WellnessPageState();
}

class _WellnessPageState extends State<WellnessPage>
    with SingleTickerProviderStateMixin {
  final WellnessService _service = WellnessService();
  late final TabController _tabs;
  late Future<WellnessDay> _future;
  late DateTime _day;

  @override
  void initState() {
    super.initState();
    _day = widget.initialDay ?? DateTime.now();
    _tabs = TabController(length: 4, vsync: this);
    _tabs.addListener(() {
      if (mounted) setState(() {});
    });
    _reload();
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  void _reload() {
    setState(() {
      _future = _service.getDay(_day);
    });
  }

  Future<void> _chooseDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _day,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (selected != null && mounted) {
      _day = selected;
      _reload();
    }
  }

  Future<void> _edit(WellnessKind kind, [WellnessEntry? entry]) async {
    final changed = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) =>
            WellnessFormPage(kind: kind, selectedDay: _day, entry: entry),
      ),
    );
    if (changed == true && mounted) _reload();
  }

  Future<void> _delete(WellnessKind kind, WellnessEntry entry) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kaydı sil?'),
        content: const Text('Bu işlem geri alınamaz.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _service.delete(kind, entry.id);
      if (mounted) _reload();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Kayıt silinemedi.')));
    }
  }

  String _title(WellnessKind kind, WellnessEntry entry) {
    switch (kind) {
      case WellnessKind.meal:
        final meal = switch (entry.field('meal_type')) {
          'breakfast' => 'Kahvaltı',
          'lunch' => 'Öğle yemeği',
          'dinner' => 'Akşam yemeği',
          _ => 'Ara öğün',
        };
        return '$meal • ${entry.field('description') ?? ''}';
      case WellnessKind.activity:
        final activity = switch (entry.field('activity_type')) {
          'walking' => 'Yürüyüş',
          'exercise' => 'Egzersiz',
          'stretching' => 'Esneme',
          _ => 'Aktivite',
        };
        return '$activity • ${entry.field('duration_minutes')} dk';
      case WellnessKind.journal:
        return switch (entry.field('mood')) {
          'good' => 'İyi hissediyorum',
          'low' => 'Pek iyi hissetmiyorum',
          _ => 'Normal hissediyorum',
        };
      case WellnessKind.vital:
        final fields = <String>[
          if (entry.field('systolic') != null)
            'Tansiyon ${entry.field('systolic')}/${entry.field('diastolic')}',
          if (entry.field('pulse') != null) 'Nabız ${entry.field('pulse')}',
          if (entry.field('weight_kg') != null)
            'Kilo ${entry.field('weight_kg')} kg',
        ];
        return fields.join(' • ');
    }
  }

  Widget _entries(WellnessKind kind, WellnessDay day) {
    final entries = day.entries(kind);
    if (entries.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Text(
            'Bu gün için ${kind.title.toLowerCase()} kaydı yok.',
            style: const TextStyle(fontSize: 17),
          ),
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 110),
      itemCount: entries.length,
      separatorBuilder: (_, _) => const SizedBox(height: 8),
      itemBuilder: (context, index) {
        final entry = entries[index];
        final time =
            '${entry.recordedAt.hour.toString().padLeft(2, '0')}:${entry.recordedAt.minute.toString().padLeft(2, '0')}';
        final note = entry.field('note');
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(8),
            child: ListTile(
              title: Text(
                _title(kind, entry),
                style: const TextStyle(fontSize: 17),
              ),
              subtitle: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(time),
                  if (note != null && note.trim().isNotEmpty) Text(note),
                ],
              ),
              trailing: PopupMenuButton<String>(
                tooltip: 'Sağlık kaydı seçenekleri',
                onSelected: (action) {
                  if (action == 'edit') _edit(kind, entry);
                  if (action == 'delete') _delete(kind, entry);
                },
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'edit', child: Text('Düzenle')),
                  PopupMenuItem(value: 'delete', child: Text('Sil')),
                ],
              ),
              onTap: () => _edit(kind, entry),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    const kinds = WellnessKind.values;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Yaşam ve Sağlık'),
        actions: [
          IconButton(
            tooltip: 'Son 7 gün',
            onPressed: () async {
              await Navigator.of(context).push<void>(
                MaterialPageRoute(builder: (_) => const WellnessHistoryPage()),
              );
              if (mounted) _reload();
            },
            icon: const Icon(Icons.history),
          ),
          IconButton(
            tooltip: 'Tarih seç',
            onPressed: _chooseDate,
            icon: const Icon(Icons.calendar_month),
          ),
          IconButton(
            tooltip: 'Yenile',
            onPressed: _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
        bottom: TabBar(
          controller: _tabs,
          isScrollable: true,
          tabs: const [
            Tab(text: 'Öğünler', icon: Icon(Icons.restaurant)),
            Tab(text: 'Aktiviteler', icon: Icon(Icons.directions_walk)),
            Tab(text: 'Günlük', icon: Icon(Icons.edit_note)),
            Tab(text: 'Ölçümler', icon: Icon(Icons.monitor_heart_outlined)),
          ],
        ),
      ),
      body: FutureBuilder<WellnessDay>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (!snapshot.hasData) {
            return Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Kayıtlar yüklenemedi. Bağlantıyı kontrol et.'),
                  TextButton(
                    onPressed: _reload,
                    child: const Text('Tekrar dene'),
                  ),
                ],
              ),
            );
          }
          final day = snapshot.data!;
          return Column(
            children: [
              Card(
                margin: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_day.day}.${_day.month}.${_day.year}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 7),
                      Text(
                        '${day.meals.length} öğün • ${day.activityTotalMinutes} dk aktivite • '
                        '${day.journals.length} günlük • ${day.vitals.length} ölçüm',
                      ),
                    ],
                  ),
                ),
              ),
              Expanded(
                child: TabBarView(
                  controller: _tabs,
                  children: [for (final kind in kinds) _entries(kind, day)],
                ),
              ),
            ],
          );
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _edit(kinds[_tabs.index]),
        icon: const Icon(Icons.add),
        label: Text('${kinds[_tabs.index].title} Ekle'),
      ),
    );
  }
}
