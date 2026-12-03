import 'package:flutter/material.dart';

import '../widgets/wellness_today_summary.dart';

import '../models/task_models.dart';
import '../models/today_models.dart';
import '../models/water_models.dart';

import '../services/task_service.dart';
import '../services/today_service.dart';
import '../services/water_service.dart';

class DashboardData {
  final TodayOverview today;
  final List<TodayTask> tasks;
  final TodayWater water;

  DashboardData({
    required this.today,
    required this.tasks,
    required this.water,
  });
}

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final TodayService _todayService = TodayService();
  final TaskService _taskService = TaskService();
  final WaterService _waterService = WaterService();

  late Future<DashboardData> _future;

  String? _processingMedicationId;
  String? _processingTaskId;
  bool _processingWater = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<DashboardData> _getDashboard() async {
    final results = await Future.wait<Object>([
      _todayService.getToday(),
      _taskService.getTodayTasks(),
      _waterService.getTodayWater(),
    ]);

    return DashboardData(
      today: results[0] as TodayOverview,
      tasks: results[1] as List<TodayTask>,
      water: results[2] as TodayWater,
    );
  }

  void _load() {
    _future = _getDashboard();
  }

  Future<void> _refresh() async {
    setState(_load);
    await _future;
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  String _timeText(String? time) {
    if (time == null || time.isEmpty) {
      return 'Saat yok';
    }

    return time.length >= 5 ? time.substring(0, 5) : time;
  }

  String _appointmentTime(DateTime date) {
    final local = date.toLocal();

    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');

    return '$hour:$minute';
  }

  String _medicationStatus(String status) {
    switch (status) {
      case 'taken':
        return 'Alındı';
      case 'skipped':
        return 'Atlandı';
      case 'missed':
        return 'Kaçırıldı';
      default:
        return 'Bekliyor';
    }
  }

  String _taskStatus(String status) {
    switch (status) {
      case 'completed':
        return 'Tamamlandı';
      case 'skipped':
        return 'Atlandı';
      default:
        return 'Bekliyor';
    }
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'taken':
      case 'completed':
        return Colors.green;
      case 'skipped':
      case 'missed':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  Future<void> _setMedicationStatus(
    TodayMedication medication,
    String status,
  ) async {
    if (_processingMedicationId != null) return;

    setState(() {
      _processingMedicationId = medication.scheduleId;
    });

    try {
      await _todayService.setMedicationAction(
        scheduleId: medication.scheduleId,
        status: status,
      );

      if (!mounted) return;

      setState(_load);

      _showMessage(
        status == 'taken'
            ? 'İlaç alındı olarak işaretlendi.'
            : 'İlaç atlandı olarak işaretlendi.',
      );
    } catch (e) {
      _showMessage('İlaç işlemi gerçekleştirilemedi.');
    } finally {
      if (mounted) {
        setState(() {
          _processingMedicationId = null;
        });
      }
    }
  }

  Future<void> _setTaskStatus(TodayTask task, String status) async {
    if (_processingTaskId != null) return;

    setState(() {
      _processingTaskId = task.taskId;
    });

    try {
      await _taskService.setTodayAction(taskId: task.taskId, status: status);

      if (!mounted) return;

      setState(_load);

      _showMessage(
        status == 'completed' ? 'Görev tamamlandı.' : 'Görev atlandı.',
      );
    } catch (e) {
      _showMessage('Görev işlemi gerçekleştirilemedi.');
    } finally {
      if (mounted) {
        setState(() {
          _processingTaskId = null;
        });
      }
    }
  }

  Future<void> _addWater(int amountMl) async {
    if (_processingWater) return;

    setState(() {
      _processingWater = true;
    });

    try {
      await _waterService.addWater(amountMl: amountMl);

      if (!mounted) return;

      setState(_load);

      _showMessage('$amountMl ml su kaydedildi.');
    } catch (e) {
      _showMessage('Su kaydedilemedi.');
    } finally {
      if (mounted) {
        setState(() {
          _processingWater = false;
        });
      }
    }
  }

  Future<void> _undoWater(String entryId) async {
    if (_processingWater) return;

    setState(() {
      _processingWater = true;
    });

    try {
      await _waterService.deleteEntry(entryId);

      if (!mounted) return;

      setState(_load);

      _showMessage('Son su kaydı geri alındı.');
    } catch (e) {
      _showMessage('Su kaydı geri alınamadı.');
    } finally {
      if (mounted) {
        setState(() {
          _processingWater = false;
        });
      }
    }
  }

  Widget _sectionTitle(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(top: 20, bottom: 10),
      child: Row(
        children: [
          Icon(icon, size: 25),
          const SizedBox(width: 10),
          Text(
            title,
            style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
          ),
        ],
      ),
    );
  }

  Widget _medicationCard(TodayMedication medication) {
    final processing = _processingMedicationId == medication.scheduleId;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.medication_outlined, size: 30),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${_timeText(medication.timeOfDay)} '
                        '${medication.medicationName}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (medication.dosage != null) Text(medication.dosage!),
                      if (medication.instructions != null)
                        Text(medication.instructions!),
                    ],
                  ),
                ),
                Text(
                  _medicationStatus(medication.status),
                  style: TextStyle(
                    color: _statusColor(medication.status),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (processing)
              const LinearProgressIndicator()
            else
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () =>
                          _setMedicationStatus(medication, 'taken'),
                      child: const Text('Aldım'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () =>
                          _setMedicationStatus(medication, 'skipped'),
                      child: const Text('Atladım'),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _taskCard(TodayTask task) {
    final processing = _processingTaskId == task.taskId;

    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.checklist_outlined, size: 30),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        task.timeOfDay == null
                            ? task.title
                            : '${_timeText(task.timeOfDay)} '
                                  '${task.title}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (task.description != null) Text(task.description!),
                    ],
                  ),
                ),
                Text(
                  _taskStatus(task.status),
                  style: TextStyle(
                    color: _statusColor(task.status),
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (processing)
              const LinearProgressIndicator()
            else
              Row(
                children: [
                  Expanded(
                    child: FilledButton(
                      onPressed: () => _setTaskStatus(task, 'completed'),
                      child: const Text('Tamamladım'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => _setTaskStatus(task, 'skipped'),
                      child: const Text('Atladım'),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _waterCard(TodayWater water) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Bugün içilen su', style: TextStyle(fontSize: 15)),
            const SizedBox(height: 6),
            Text(
              '${water.totalMl} ml',
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            if (_processingWater)
              const LinearProgressIndicator()
            else
              Row(
                children: [
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: () => _addWater(200),
                      child: const Text('+200 ml'),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: FilledButton.tonal(
                      onPressed: () => _addWater(250),
                      child: const Text('+250 ml'),
                    ),
                  ),
                ],
              ),
            if (water.entries.isNotEmpty) ...[
              const SizedBox(height: 8),
              TextButton.icon(
                onPressed: _processingWater
                    ? null
                    : () => _undoWater(water.entries.first.id),
                icon: const Icon(Icons.undo),
                label: const Text('Son eklemeyi geri al'),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bugün')),
      body: FutureBuilder<DashboardData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: FilledButton.icon(
                onPressed: () {
                  setState(_load);
                },
                icon: const Icon(Icons.refresh),
                label: const Text('Tekrar Dene'),
              ),
            );
          }

          final data = snapshot.data!;

          final appointments = data.today.appointments
              .where((appointment) => appointment.status != 'cancelled')
              .toList();

          final completedTasks = data.tasks
              .where((task) => task.status == 'completed')
              .length;

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  'Günün Özeti',
                  style: Theme.of(context).textTheme.headlineSmall
                      ?.copyWith(fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  '${data.today.medications.length} ilaç zamanı'
                  ' • '
                  '$completedTasks/${data.tasks.length} görev'
                  ' • '
                  '${appointments.length} randevu',
                ),

                _sectionTitle('İlaçlar', Icons.medication),

                if (data.today.medications.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(18),
                      child: Text('Bugün için ilaç programı bulunmuyor.'),
                    ),
                  )
                else
                  ...data.today.medications.map(_medicationCard),

                _sectionTitle('Günlük Görevler', Icons.checklist),

                if (data.tasks.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(18),
                      child: Text('Bugün için görev bulunmuyor.'),
                    ),
                  )
                else
                  ...data.tasks.map(_taskCard),

                _sectionTitle('Su Takibi', Icons.water_drop_outlined),

                _waterCard(data.water),

                const WellnessTodaySummary(),

                _sectionTitle('Randevular', Icons.calendar_month),

                if (appointments.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(18),
                      child: Text('Bugün için randevu bulunmuyor.'),
                    ),
                  )
                else
                  ...appointments.map(
                    (appointment) => Card(
                      margin: const EdgeInsets.only(bottom: 10),
                      child: ListTile(
                        leading: const Icon(Icons.local_hospital_outlined),
                        title: Text(appointment.title),
                        subtitle: Text(
                          [
                            _appointmentTime(appointment.appointmentAt),
                            if (appointment.hospitalName != null)
                              appointment.hospitalName!,
                          ].join(' • '),
                        ),
                      ),
                    ),
                  ),

                const SizedBox(height: 80),
              ],
            ),
          );
        },
      ),
    );
  }
}
