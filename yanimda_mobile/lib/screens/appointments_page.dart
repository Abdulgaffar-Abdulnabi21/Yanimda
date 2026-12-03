import 'package:flutter/material.dart';

import '../models/appointment_models.dart';
import '../services/appointment_service.dart';
import 'appointment_form_page.dart';

class AppointmentsPage extends StatefulWidget {
  const AppointmentsPage({super.key});

  @override
  State<AppointmentsPage> createState() => _AppointmentsPageState();
}

class _AppointmentsPageState extends State<AppointmentsPage> {
  final AppointmentService _service = AppointmentService();

  late Future<List<Appointment>> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = _service.getAppointments();
  }

  String _formatDateTime(DateTime date) {
    final local = date.toLocal();

    final day = local.day.toString().padLeft(2, '0');

    final month = local.month.toString().padLeft(2, '0');

    final hour = local.hour.toString().padLeft(2, '0');

    final minute = local.minute.toString().padLeft(2, '0');

    return '$day.$month.${local.year} '
        '$hour:$minute';
  }

  String _statusText(String status) {
    switch (status) {
      case 'completed':
        return 'Tamamlandı';
      case 'cancelled':
        return 'İptal';
      default:
        return 'Planlandı';
    }
  }

  Future<void> _openForm({Appointment? appointment}) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AppointmentFormPage(appointment: appointment),
      ),
    );

    if (changed == true) {
      setState(_load);
    }
  }

  Future<void> _cancel(Appointment appointment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Randevuyu iptal et'),
          content: Text('${appointment.title} iptal edilsin mi?'),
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
              child: const Text('İptal Et'),
            ),
          ],
        );
      },
    );

    if (confirmed != true) return;

    await _service.cancelAppointment(appointment.id);

    if (!mounted) return;

    setState(_load);
  }

  void _showDetails(Appointment appointment) {
    showModalBottomSheet(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  appointment.title,
                  style: Theme.of(context).textTheme.headlineSmall,
                ),

                const SizedBox(height: 20),

                Text(
                  'Tarih: '
                  '${_formatDateTime(appointment.appointmentAt)}',
                ),

                if (appointment.hospitalName != null)
                  Text(
                    'Hastane: '
                    '${appointment.hospitalName}',
                  ),

                if (appointment.department != null)
                  Text(
                    'Bölüm: '
                    '${appointment.department}',
                  ),

                if (appointment.doctorName != null)
                  Text(
                    'Doktor: '
                    '${appointment.doctorName}',
                  ),

                if (appointment.address != null)
                  Text(
                    'Adres: '
                    '${appointment.address}',
                  ),

                if (appointment.notes != null) ...[
                  const SizedBox(height: 12),
                  Text('Not: ${appointment.notes}'),
                ],

                const SizedBox(height: 12),

                Text(
                  'Durum: '
                  '${_statusText(appointment.status)}',
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _appointmentCard(Appointment appointment) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: ListTile(
        onTap: () => _showDetails(appointment),
        leading: const CircleAvatar(child: Icon(Icons.local_hospital_outlined)),
        title: Text(
          appointment.title,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          [
            _formatDateTime(appointment.appointmentAt),
            if (appointment.hospitalName != null) appointment.hospitalName!,
            _statusText(appointment.status),
          ].join('\n'),
        ),
        isThreeLine: true,
        trailing: PopupMenuButton<String>(
          onSelected: (value) {
            if (value == 'edit') {
              _openForm(appointment: appointment);
            }

            if (value == 'cancel') {
              _cancel(appointment);
            }
          },
          itemBuilder: (_) => [
            const PopupMenuItem(value: 'edit', child: Text('Düzenle')),
            if (appointment.status == 'scheduled')
              const PopupMenuItem(value: 'cancel', child: Text('İptal Et')),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Randevular')),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openForm(),
        icon: const Icon(Icons.add),
        label: const Text('Randevu Ekle'),
      ),
      body: FutureBuilder<List<Appointment>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return const Center(child: Text('Randevular alınamadı.'));
          }

          final appointments = snapshot.data ?? [];

          if (appointments.isEmpty) {
            return const Center(child: Text('Henüz randevu eklenmemiş.'));
          }

          final now = DateTime.now();

          final upcoming = appointments
              .where(
                (appointment) =>
                    appointment.status == 'scheduled' &&
                    appointment.appointmentAt.toLocal().isAfter(now),
              )
              .toList();

          final history = appointments
              .where((appointment) => !upcoming.contains(appointment))
              .toList();

          return RefreshIndicator(
            onRefresh: () async {
              setState(_load);
              await _future;
            },
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'Yaklaşan',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 10),

                if (upcoming.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Yaklaşan randevu bulunmuyor.'),
                    ),
                  )
                else
                  ...upcoming.map(_appointmentCard),

                const SizedBox(height: 24),

                const Text(
                  'Geçmiş / İptal',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),

                const SizedBox(height: 10),

                if (history.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text('Geçmiş randevu bulunmuyor.'),
                    ),
                  )
                else
                  ...history.map(_appointmentCard),

                const SizedBox(height: 80),
              ],
            ),
          );
        },
      ),
    );
  }
}
