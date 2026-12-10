import 'package:dio/dio.dart';
import 'package:flutter/material.dart';

import '../widgets/wellness_today_summary.dart';
import '../widgets/adaptive_action_pair.dart';
import '../services/accessibility_settings.dart';

import '../models/task_models.dart';
import '../models/today_models.dart';
import '../models/water_models.dart';

import '../services/offline_list_cache.dart';
import '../services/profile_service.dart';
import '../services/task_service.dart';
import '../services/token_storage.dart';
import '../services/today_service.dart';
import '../services/water_service.dart';
import 'water_tracking_page.dart';

class DashboardData {
  final TodayOverview? today;
  final List<TodayTask>? tasks;
  final TodayWater? water;

  DashboardData({
    this.today,
    this.tasks,
    this.water,
  });

  bool get complete => today != null && tasks != null && water != null;
}

class _FetchPart<T> {
  const _FetchPart({this.value, this.error});

  final T? value;
  final Object? error;
}

/// Bugün ekranı ya güncel sunucu verilerini ya da aynı gün kaydedilmiş
/// salt-okunur yerel anlık görüntüyü gösterir. İkisini birleştirmez.
class DashboardLoadResult {
  const DashboardLoadResult.online(DashboardData value)
      : online = value,
        offline = null,
        cachedAt = null;

  const DashboardLoadResult.offline(
    Map<String, dynamic> value,
    DateTime savedAt,
  ) : online = null,
      offline = value,
      cachedAt = savedAt;

  final DashboardData? online;
  final Map<String, dynamic>? offline;
  final DateTime? cachedAt;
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
  final ProfileService _profileService = ProfileService();
  final TokenStorage _tokenStorage = TokenStorage();

  late Future<DashboardLoadResult> _future;

  String? _processingMedicationId;
  String? _processingTaskId;
  bool _processingWater = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  static String _dayKey(DateTime date) {
    final local = date.toLocal();
    return '${local.year.toString().padLeft(4, '0')}-'
        '${local.month.toString().padLeft(2, '0')}-'
        '${local.day.toString().padLeft(2, '0')}';
  }

  static bool _isConnectionFailure(DioException error) {
    return error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout;
  }

  Future<void> _storeSnapshot(DashboardData data) async {
    if (!data.complete) return;
    final today = data.today!;
    final tasks = data.tasks!;
    final water = data.water!;
    // A server date/timezone mismatch must not create a misleading
    // offline summary under the current phone date.
    if (_dayKey(today.date) != _dayKey(DateTime.now())) {
      debugPrint('Bugün önbelleği atlandı: sunucu tarihi farklı.');
      return;
    }
    try {
      // Başka hesaba ait verinin yanlışlıkla gösterilmesini önlemek için
      // her kayıt, sunucudan doğrulanmış kullanıcı kimliği altında saklanır.
      final account = await _profileService.getAccount();
      final snapshot = <String, dynamic>{
        'day': _dayKey(DateTime.now()),
        'medications': today.medications.map((medication) => {
          'title': '${_timeText(medication.timeOfDay)} ${medication.medicationName}',
          'detail': [
            if (medication.dosage != null) medication.dosage!,
            if (medication.instructions != null) medication.instructions!,
          ].join(' • '),
          'status': _medicationStatus(medication.status),
        }).toList(growable: false),
        'tasks': tasks.map((task) => {
          'title': task.timeOfDay == null
              ? task.title
              : '${_timeText(task.timeOfDay)} ${task.title}',
          'detail': task.description ?? '',
          'status': _taskStatus(task.status),
        }).toList(growable: false),
        'appointments': today.appointments
            .where((appointment) => appointment.status != 'cancelled')
            .map((appointment) => {
              'title': appointment.title,
              'detail': [
                _appointmentTime(appointment.appointmentAt),
                if (appointment.hospitalName != null) appointment.hospitalName!,
              ].join(' • '),
              'status': '',
            }).toList(growable: false),
        'water_total_ml': water.totalMl,
      };
      await OfflineListCache.instance.save(
        userId: account.id,
        category: OfflineListCache.today,
        entries: [snapshot],
      );
      await _tokenStorage.rememberVerifiedUser(account.id);
    } catch (error) {
      // Yerel kayıt hatası, internetteki Bugün ekranını engellemez.
      debugPrint('Bugün önbelleği kaydedilemedi: $error');
    }
  }

  Future<CachedOfflineList?> _readSnapshot() async {
    try {
      final userId = await _tokenStorage.getFreshVerifiedUserId();
      if (userId == null) return null;
      final cache = await OfflineListCache.instance.read(
        userId: userId,
        category: OfflineListCache.today,
      );
      if (cache == null || cache.entries.length != 1) return null;

      // Önceki günün ilaç/su/görev durumları bugünmüş gibi görünmemeli.
      final now = DateTime.now();
      final age = now.toUtc().difference(cache.cachedAt.toUtc());
      if (age.isNegative || age > const Duration(hours: 24)) return null;
      if (cache.entries.single['day'] != _dayKey(now)) return null;
      return cache;
    } catch (error) {
      debugPrint('Bugün önbelleği okunamadı: $error');
      return null;
    }
  }

  Future<_FetchPart<T>> _fetchPart<T>(Future<T> Function() load) async {
    try {
      return _FetchPart<T>(value: await load());
    } catch (error) {
      // Bir sunucu servisindeki hata diğer bölümleri boşaltmamalı.
      debugPrint('Bugün bölüm verisi yüklenemedi: $error');
      return _FetchPart<T>(error: error);
    }
  }

  Future<DashboardLoadResult> _getDashboard() async {
    // İstekler paralel başlar; hepsinin bitmesini bekleriz.
    // Örneğin su isteği hata verirse ilaç ve görevler yine gösterilir.
    final todayFuture = _fetchPart<TodayOverview>(_todayService.getToday);
    final tasksFuture = _fetchPart<List<TodayTask>>(_taskService.getTodayTasks);
    final waterFuture = _fetchPart<TodayWater>(_waterService.getTodayWater);

    final todayPart = await todayFuture;
    final tasksPart = await tasksFuture;
    final waterPart = await waterFuture;

    final data = DashboardData(
      today: todayPart.value,
      tasks: tasksPart.value,
      water: waterPart.value,
    );
    if (data.today != null || data.tasks != null || data.water != null) {
      if (data.complete) await _storeSnapshot(data);
      return DashboardLoadResult.online(data);
    }

    final failures = [todayPart.error, tasksPart.error, waterPart.error];
    final onlyConnectivityFailures = failures.every(
      (error) => error is DioException && _isConnectionFailure(error),
    );
    if (onlyConnectivityFailures) {
      final cached = await _readSnapshot();
      if (cached != null) {
        return DashboardLoadResult.offline(
          cached.entries.single,
          cached.cachedAt,
        );
      }
    }
    // Yetki/şema/sunucu hatasını eski veriyle örtme.
    throw failures.firstWhere(
      (error) => error != null,
      orElse: () => StateError('Bugün verileri alınamadı.'),
    )!;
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

  Future<bool> _confirmUndo(String subject) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('İşlemi geri al'),
        content: Text('$subject durumunu geri almak istiyor musunuz?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx,false),child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx,true),child: const Text('Geri Al')),
        ],
      ),
    );
    return result == true;
  }

  Future<void> _setMedicationStatus(
    TodayMedication medication,
    String status,
  ) async {
    if (_processingMedicationId != null) return;
    if (status == 'pending' && !await _confirmUndo('İlaç')) return;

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

      _showMessage(status == 'pending' ? 'İlaç durumu geri alındı.' :
        status == 'taken' ? 'İlaç alındı olarak işaretlendi.'
            : 'İlaç atlandı olarak işaretlendi.');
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
    if (status == 'pending' && !await _confirmUndo('Görev')) return;

    setState(() {
      _processingTaskId = task.taskId;
    });

    try {
      await _taskService.setTodayAction(taskId: task.taskId, status: status);

      if (!mounted) return;

      setState(_load);

      _showMessage(
        status == 'pending' ? 'Görev durumu geri alındı.' :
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
          Expanded(
            child: Text(
              title,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
            ),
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
                Flexible(
                  child: Text(
                    'Durum: ${_medicationStatus(medication.status)}',
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      color: AccessibilitySettings.instance.highContrast
                          ? Theme.of(context).colorScheme.onSurface
                          : _statusColor(medication.status),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (processing)
              const LinearProgressIndicator()
            else if (medication.status == 'pending')
              AdaptiveActionPair(
                primary: FilledButton(
                  onPressed: () => _setMedicationStatus(medication, 'taken'),
                  child: const Text('Aldım'),
                ),
                secondary: OutlinedButton(
                  onPressed: () => _setMedicationStatus(medication, 'skipped'),
                  child: const Text('Atladım'),
                ),
              )
            else
              TextButton.icon(
                onPressed: () => _setMedicationStatus(medication, 'pending'),
                icon: const Icon(Icons.undo),
                label: const Text('İlaç durumunu geri al'),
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
                Flexible(
                  child: Text(
                    'Durum: ${_taskStatus(task.status)}',
                    textAlign: TextAlign.end,
                    style: TextStyle(
                      color: AccessibilitySettings.instance.highContrast
                          ? Theme.of(context).colorScheme.onSurface
                          : _statusColor(task.status),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            if (processing)
              const LinearProgressIndicator()
            else if (task.status == 'pending')
              AdaptiveActionPair(
                primary: FilledButton(
                  onPressed: () => _setTaskStatus(task, 'completed'),
                  child: const Text('Tamamladım'),
                ),
                secondary: OutlinedButton(
                  onPressed: () => _setTaskStatus(task, 'skipped'),
                  child: const Text('Atladım'),
                ),
              )
            else
              TextButton.icon(
                onPressed: () => _setTaskStatus(task, 'pending'),
                icon: const Icon(Icons.undo),
                label: const Text('Görev durumunu geri al'),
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
            Row(children: [
              const Expanded(child: Text('Bugün içilen su', style: TextStyle(fontSize: 15))),
              TextButton.icon(onPressed: () async {
                await Navigator.push(context,MaterialPageRoute<void>(builder: (_) => const WaterTrackingPage()));
                if (mounted) setState(_load);
              },icon: const Icon(Icons.tune),label: const Text('Hedef ve geçmiş')),
            ]),
            const SizedBox(height: 6),
            Text(
              '${water.totalMl} ml',
              style: const TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 16),
            if (_processingWater)
              const LinearProgressIndicator()
            else
              AdaptiveActionPair(
                primary: FilledButton.tonal(
                  onPressed: () => _addWater(200),
                  child: const Text('+200 ml'),
                ),
                secondary: FilledButton.tonal(
                  onPressed: () => _addWater(250),
                  child: const Text('+250 ml'),
                ),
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

  static List<Map<String, dynamic>> _snapshotRows(Object? value) {
    if (value is! List) return const [];
    try {
      return value
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList(growable: false);
    } catch (_) {
      return const [];
    }
  }

  Widget _cachedSection(
    String heading,
    IconData icon,
    List<Map<String, dynamic>> rows,
    String emptyMessage,
  ) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _sectionTitle(heading, icon),
        if (rows.isEmpty)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Text(emptyMessage),
            ),
          )
        else
          ...rows.map((item) {
            final detail = item['detail']?.toString() ?? '';
            final status = item['status']?.toString() ?? '';
            return Card(
              child: ListTile(
                title: Text(item['title']?.toString() ?? 'Kayıt'),
                subtitle: [
                  if (detail.isNotEmpty) detail,
                  if (status.isNotEmpty) 'Kaydedilen durum: $status',
                ].isEmpty
                    ? null
                    : Text([
                        if (detail.isNotEmpty) detail,
                        if (status.isNotEmpty) 'Kaydedilen durum: $status',
                      ].join('\n')),
                leading: Icon(icon),
              ),
            );
          }),
      ],
    );
  }

  Widget _unavailableCard(String message) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Row(
          children: [
            const Icon(Icons.info_outline),
            const SizedBox(width: 10),
            Expanded(child: Text('$message. Daha sonra yenileyin.')),
          ],
        ),
      ),
    );
  }

  Widget _offlineToday(
    Map<String, dynamic> snapshot,
    DateTime cachedAt,
  ) {
    final date = cachedAt.toLocal();
    final stamp = '${date.day.toString().padLeft(2, '0')}.'
        '${date.month.toString().padLeft(2, '0')}.${date.year} '
        '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
    final waterTotal = snapshot['water_total_ml'];
    final waterText = waterTotal is num ? waterTotal.toString() : 'Bilinmiyor';

    return RefreshIndicator(
      onRefresh: _refresh,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        children: [
          Semantics(
            liveRegion: true,
            child: Card(
              color: Theme.of(context).colorScheme.secondaryContainer,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.wifi_off_outlined),
                        SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Çevrimdışı — yalnızca görüntüleme',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text('Son kayıt: $stamp. Sunucudaki bilgiler değişmiş olabilir.'),
                    const SizedBox(height: 6),
                    const Text(
                      'İlaç alındı/atlandı, görev tamamlandı ve su ekleme '
                      'işlemleri internetsiz kaydedilmez. Bu ekran yalnızca '
                      'bugün daha önce yüklenmiş bilgileri gösterir.',
                    ),
                  ],
                ),
              ),
            ),
          ),
          _cachedSection(
            'İlaç saatleri',
            Icons.medication_outlined,
            _snapshotRows(snapshot['medications']),
            'Kaydedilmiş ilaç saati yok.',
          ),
          _cachedSection(
            'Günlük görevler',
            Icons.checklist_outlined,
            _snapshotRows(snapshot['tasks']),
            'Kaydedilmiş günlük görev yok.',
          ),
          _sectionTitle('Su takibi', Icons.water_drop_outlined),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Text('Son kaydedilen miktar: $waterText ml'),
            ),
          ),
          _cachedSection(
            'Randevular',
            Icons.calendar_month_outlined,
            _snapshotRows(snapshot['appointments']),
            'Kaydedilmiş randevu yok.',
          ),
          const SizedBox(height: 80),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Bugün')),
      body: FutureBuilder<DashboardLoadResult>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError || !snapshot.hasData) {
            return Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.wifi_off_outlined, size: 42),
                    const SizedBox(height: 12),
                    const Text(
                      'Bugünkü bilgiler alınamadı. İnternet bağlantısını '
                      'kontrol edip yeniden deneyin.',
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: () => setState(_load),
                      icon: const Icon(Icons.refresh),
                      label: const Text('Tekrar Dene'),
                    ),
                  ],
                ),
              ),
            );
          }

          final loaded = snapshot.data!;
          if (loaded.offline != null && loaded.cachedAt != null) {
            return _offlineToday(loaded.offline!, loaded.cachedAt!);
          }
          final data = loaded.online!;

          final appointments = data.today?.appointments
                  .where((appointment) => appointment.status != 'cancelled')
                  .toList() ??
              [];

          final completedTasks = data.tasks
                  ?.where((task) => task.status == 'completed')
                  .length ??
              0;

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
                  '${data.today?.medications.length.toString() ?? "—"} ilaç zamanı'
                  ' • '
                  '${data.tasks == null ? "—" : "$completedTasks/${data.tasks!.length}"} görev'
                  ' • '
                  '${data.today == null ? "—" : appointments.length.toString()} randevu',
                ),

                _sectionTitle('İlaçlar', Icons.medication),

                if (data.today == null)
                  _unavailableCard('İlaç programı alınamadı')
                else if (data.today!.medications.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(18),
                      child: Text('Bugün için ilaç programı bulunmuyor.'),
                    ),
                  )
                else
                  ...data.today!.medications.map(_medicationCard),

                _sectionTitle('Günlük Görevler', Icons.checklist),

                if (data.tasks == null)
                  _unavailableCard('Günlük görevler alınamadı')
                else if (data.tasks!.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(18),
                      child: Text('Bugün için görev bulunmuyor.'),
                    ),
                  )
                else
                  ...data.tasks!.map(_taskCard),

                _sectionTitle('Su Takibi', Icons.water_drop_outlined),

                if (data.water == null)
                  _unavailableCard('Su takibi alınamadı')
                else
                  _waterCard(data.water!),

                const WellnessTodaySummary(),

                _sectionTitle('Randevular', Icons.calendar_month),

                if (data.today == null)
                  _unavailableCard('Randevular alınamadı')
                else if (appointments.isEmpty)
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
