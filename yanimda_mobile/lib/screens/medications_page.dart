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

  late Future<List<Medication>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = _service.getMedications();
  }

  Future<void> _openForm({Medication? medication}) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => MedicationFormPage(medication: medication),
      ),
    );

    if (changed == true) {
      setState(_load);
    }
  }

  Future<void> _openSchedules(Medication medication) async {
    await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MedicationSchedulesPage(medication: medication),
      ),
    );

    if (mounted) {
      setState(_load);
    }
  }

  Future<void> _deactivate(Medication medication) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('İlacı pasife al'),
          content: Text('${medication.name} pasife alınsın mı?'),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context, false);
              },
              child: const Text('Vazgeç'),
            ),
            FilledButton(
              onPressed: () {
                Navigator.pop(context, true);
              },
              child: const Text('Pasife Al'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    await _service.deactivateMedication(medication.id);

    if (!mounted) return;

    setState(_load);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('İlaçlar')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('İlaç Ekle'),
      ),
      body: FutureBuilder<List<Medication>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return const Center(child: Text('İlaçlar alınamadı.'));
          }

          final medications = snapshot.data ?? [];

          if (medications.isEmpty) {
            return const Center(child: Text('Henüz ilaç eklenmemiş.'));
          }

          return RefreshIndicator(
            onRefresh: () async {
              setState(_load);
              await _future;
            },
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: medications.length,
              itemBuilder: (context, index) {
                final medication = medications[index];

                return Card(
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
                          color: medication.isActive ? null : Colors.grey,
                        ),
                      ),
                      subtitle: Text(
                        [
                          if (medication.dosage != null) medication.dosage!,
                          medication.isActive ? 'Aktif' : 'Pasif',
                        ].join(' • '),
                      ),
                      onTap: () => _openSchedules(medication),
                      trailing: PopupMenuButton<String>(
                        onSelected: (value) {
                          if (value == 'schedules') {
                            _openSchedules(medication);
                          }

                          if (value == 'edit') {
                            _openForm(medication: medication);
                          }

                          if (value == 'deactivate') {
                            _deactivate(medication);
                          }
                        },
                        itemBuilder: (_) => [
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
                );
              },
            ),
          );
        },
      ),
    );
  }
}
