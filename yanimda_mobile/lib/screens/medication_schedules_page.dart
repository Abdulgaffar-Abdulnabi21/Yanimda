import 'package:flutter/material.dart';

import '../models/medication_models.dart';
import '../services/medication_service.dart';
import 'medication_schedule_form_page.dart';

class MedicationSchedulesPage extends StatefulWidget {
  final Medication medication;

  const MedicationSchedulesPage({super.key, required this.medication});

  @override
  State<MedicationSchedulesPage> createState() =>
      _MedicationSchedulesPageState();
}

class _MedicationSchedulesPageState extends State<MedicationSchedulesPage> {
  final MedicationService _service = MedicationService();

  late Future<MedicationSchedulesResult> _future;

  static const _dayNames = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = _service.getSchedulesWithSource(widget.medication);
  }

  String _daysText(MedicationSchedule schedule) {
    if (schedule.daysOfWeek == null) {
      return 'Her gün';
    }

    return schedule.daysOfWeek!
        .map((day) => day >= 0 && day < _dayNames.length ? _dayNames[day] : '?')
        .join(', ');
  }

  Future<void> _openForm({MedicationSchedule? schedule}) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => MedicationScheduleFormPage(
          medicationId: widget.medication.id,
          schedule: schedule,
        ),
      ),
    );

    if (changed == true) {
      setState(_load);
    }
  }

  Future<void> _deactivate(MedicationSchedule schedule) async {
    await _service.deactivateSchedule(schedule.id);

    if (!mounted) return;

    setState(_load);
  }

  Future<void> _refresh() async {
    setState(_load);
    try {
      await _future;
    } catch (_) {
      // Error is shown in FutureBuilder.
    }
  }

  String _cacheDate(DateTime value) {
    final date = value.toLocal();
    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');
    final hour = date.hour.toString().padLeft(2, '0');
    final minute = date.minute.toString().padLeft(2, '0');
    return '$day.$month.${date.year} $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MedicationSchedulesResult>(
      future: _future,
      builder: (context, snapshot) {
        final result = snapshot.data;
        final offline = result?.isOffline ?? false;
        final schedules = result?.schedules ?? <MedicationSchedule>[];
        Widget body;
        if (snapshot.connectionState == ConnectionState.waiting) {
          body = const Center(child: CircularProgressIndicator());
        } else if (snapshot.hasError || !snapshot.hasData) {
          body = Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'İlaç saatleri alınamadı. İnternet bağlantısını kontrol edin. '
                    'Bu ilaç için çevrimdışı kayıt bulunmuyor olabilir.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton.icon(
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Tekrar Dene'),
                  ),
                ],
              ),
            ),
          );
        } else {
          body = RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                if (offline) ...[
                  Card(
                    color: Theme.of(context).colorScheme.tertiaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.wifi_off),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Çevrimdışı — yalnızca görüntüleme',
                                  style: TextStyle(fontWeight: FontWeight.bold),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Text('Son kayıt: ${_cacheDate(result!.cachedAt!)}. '
                              'Saatler sonradan değişmiş olabilir.'),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (schedules.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('Henüz ilaç saati eklenmemiş.'),
                  ),
                for (final schedule in schedules)
                  Card(
                    child: ListTile(
                      leading: const CircleAvatar(child: Icon(Icons.alarm)),
                      title: Text(schedule.timeOfDay.length >= 5
                          ? schedule.timeOfDay.substring(0, 5)
                          : schedule.timeOfDay),
                      subtitle: Text(
                        '${_daysText(schedule)} • '
                        '${schedule.isActive ? "Aktif" : "Pasif"}',
                      ),
                      trailing: offline
                          ? const Tooltip(
                              message: 'Çevrimdışı düzenleme kapalı',
                              child: Icon(Icons.lock_outline),
                            )
                          : PopupMenuButton<String>(
                              tooltip: 'İlaç saati seçenekleri',
                              onSelected: (value) {
                                if (value == 'edit') {
                                  _openForm(schedule: schedule);
                                }
                                if (value == 'deactivate') {
                                  _deactivate(schedule);
                                }
                              },
                              itemBuilder: (_) => [
                                const PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Düzenle'),
                                ),
                                if (schedule.isActive)
                                  const PopupMenuItem(
                                    value: 'deactivate',
                                    child: Text('Pasife Al'),
                                  ),
                              ],
                            ),
                    ),
                  ),
                const SizedBox(height: 80),
              ],
            ),
          );
        }
        return Scaffold(
          appBar: AppBar(title: Text('${widget.medication.name} Saatleri')),
          floatingActionButton: snapshot.hasData && !offline
              ? FloatingActionButton.extended(
                  onPressed: () => _openForm(),
                  icon: const Icon(Icons.add_alarm),
                  label: const Text('Saat Ekle'),
                )
              : null,
          body: body,
        );
      },
    );
  }
}
