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

  late Future<List<MedicationSchedule>> _future;

  static const _dayNames = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = _service.getSchedules(widget.medication.id);
  }

  String _daysText(MedicationSchedule schedule) {
    if (schedule.daysOfWeek == null) {
      return 'Her gün';
    }

    return schedule.daysOfWeek!.map((day) => _dayNames[day]).join(', ');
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

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('${widget.medication.name} Saatleri')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add_alarm),
        label: const Text('Saat Ekle'),
      ),
      body: FutureBuilder<List<MedicationSchedule>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return const Center(child: Text('İlaç saatleri alınamadı.'));
          }

          final schedules = snapshot.data ?? [];

          if (schedules.isEmpty) {
            return const Center(child: Text('Henüz ilaç saati eklenmemiş.'));
          }

          return RefreshIndicator(
            onRefresh: () async {
              setState(_load);
              await _future;
            },
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: schedules.length,
              itemBuilder: (context, index) {
                final schedule = schedules[index];

                return Card(
                  child: ListTile(
                    leading: CircleAvatar(child: const Icon(Icons.alarm)),
                    title: Text(schedule.timeOfDay.substring(0, 5)),
                    subtitle: Text(
                      '${_daysText(schedule)}'
                      ' • '
                      '${schedule.isActive ? "Aktif" : "Pasif"}',
                    ),
                    trailing: PopupMenuButton<String>(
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
                );
              },
            ),
          );
        },
      ),
    );
  }
}
