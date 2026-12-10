import 'package:flutter/material.dart';

import '../models/medication_models.dart';
import '../services/medication_service.dart';
import 'medication_form_page.dart';
import 'medication_schedules_page.dart';

class MedicationsPage extends StatefulWidget {
  const MedicationsPage({super.key});

  @override
  State<MedicationsPage> createState() => _MedicationsPageState();
}

class _MedicationsPageState extends State<MedicationsPage> {
  final MedicationService _service = MedicationService();
  late Future<MedicationListResult> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = _service.getMedicationsWithSource();
  }

  Future<void> _refresh() async {
    setState(_load);
    try {
      await _future;
    } catch (_) {
      // FutureBuilder shows the error; do not crash on pull-to-refresh.
    }
  }

  Future<void> _openForm({Medication? medication}) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => MedicationFormPage(medication: medication),
      ),
    );
    if (changed == true && mounted) setState(_load);
  }

  Future<void> _openSchedules(Medication medication) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MedicationSchedulesPage(medication: medication),
      ),
    );
    if (mounted) setState(_load);
  }

  Future<void> _deactivate(Medication medication) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('İlacı pasife al'),
        content: Text('${medication.name} pasife alınsın mı?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Pasife Al'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _service.deactivateMedication(medication.id);
    if (mounted) setState(_load);
  }

  Future<void> _reactivate(Medication medication) async {
    final answer = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('İlacı yeniden aktifleştir'),
        content: Text('${medication.name} yeniden aktif olsun mu?\n'
            'İlaç saatleri yeniden hatırlatma oluşturabilir. Saatlerini kontrol edin.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx,false),child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx,true),child: const Text('Aktifleştir')),
        ],
      ),
    );
    if (answer != true) return;
    try {
      await _service.reactivateMedication(medication);
      if (mounted) setState(_load);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('İlaç aktifleştirilemedi.')),
      );
      }
    }
  }

  String _formatCacheDate(DateTime date) {
    final local = date.toLocal();
    final day = local.day.toString().padLeft(2, '0');
    final month = local.month.toString().padLeft(2, '0');
    final hour = local.hour.toString().padLeft(2, '0');
    final minute = local.minute.toString().padLeft(2, '0');
    return '$day.$month.${local.year} $hour:$minute';
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<MedicationListResult>(
      future: _future,
      builder: (context, snapshot) {
        final result = snapshot.data;
        final isOffline = result?.isOffline ?? false;
        final medications = result?.medications ?? <Medication>[];

        Widget body;
        if (snapshot.connectionState == ConnectionState.waiting) {
          body = const Center(child: CircularProgressIndicator());
        } else if (snapshot.hasError) {
          body = Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text(
                    'İlaçlar yüklenemedi. İnternet bağlantısını kontrol edin. '
                    'Bu cihazda kullanılabilir güncel bir önbellek de olmayabilir.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _refresh,
                    child: const Text('Tekrar dene'),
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
                if (isOffline) ...[
                  Card(
                    color: Theme.of(context).colorScheme.tertiaryContainer,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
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
                          const SizedBox(height: 6),
                          Text(
                            'Son kaydedilen liste: '
                            '${_formatCacheDate(result!.cachedAt!)}. '
                            'İlaçlar değişmiş olabilir. İlaç saatleri daha önce '
                            'açılmışsa çevrimdışı da görüntülenebilir.',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (medications.isEmpty)
                  const Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                      'Listede ilaç bulunmuyor.',
                      textAlign: TextAlign.center,
                    ),
                  ),
                for (final medication in medications)
                  Card(
                    margin: const EdgeInsets.only(bottom: 12),
                    child: Padding(
                      padding: const EdgeInsets.all(4),
                      child: ListTile(
                        leading: CircleAvatar(
                          child: Icon(
                            medication.isActive
                                ? Icons.medication
                                : Icons.medication_outlined,
                          ),
                        ),
                        title: Text(
                          medication.name,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: medication.isActive
                                ? null
                                : Theme.of(context).colorScheme.onSurfaceVariant,
                          ),
                        ),
                        subtitle: Text(
                          [
                            if (medication.dosage != null) medication.dosage!,
                            medication.isActive ? 'Aktif' : 'Pasif',
                          ].join(' • '),
                        ),
                        onTap: () => _openSchedules(medication),
                        trailing: isOffline
                            ? const Tooltip(
                                message: 'Saatleri görüntülemek için ilaca dokunun',
                                child: Icon(Icons.lock_outline),
                              )
                            : PopupMenuButton<String>(
                tooltip: 'İlaç seçenekleri',
                                onSelected: (value) {
                                  if (value == 'schedules') {
                                    _openSchedules(medication);
                                  } else if (value == 'edit') {
                                    _openForm(medication: medication);
                                  } else if (value == 'deactivate') {
                                    _deactivate(medication);
                                  } else if (value == 'reactivate') {
                                    _reactivate(medication);
                                  }
                                },
                                itemBuilder: (_) => [
                                  if (!medication.isActive) const PopupMenuItem(
                                    value: 'reactivate',
                                    child: Text('Yeniden Aktifleştir'),
                                  ),
                                  const PopupMenuItem(
                                    value: 'schedules',
                                    child: Text('Saatler'),
                                  ),
                                  const PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Düzenle'),
                                  ),
                                  if (medication.isActive)
                                    const PopupMenuItem(
                                      value: 'deactivate',
                                      child: Text('Pasife Al'),
                                    ),
                                ],
                              ),
                      ),
                    ),
                  ),
              ],
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(title: const Text('İlaçlar')),
          floatingActionButton: snapshot.hasData && !isOffline
              ? FloatingActionButton.extended(
                  onPressed: () => _openForm(),
                  icon: const Icon(Icons.add),
                  label: const Text('İlaç Ekle'),
                )
              : null,
          body: body,
        );
      },
    );
  }
}
