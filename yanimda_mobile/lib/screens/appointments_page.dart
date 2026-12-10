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

  late Future<AppointmentListResult> _future;

  @override
  void initState() {
    super.initState();
    _load();
  }

  void _load() {
    _future = _service.getAppointmentsWithSource();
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
      case 'not_attended':
        return 'Gidilmedi';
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

  Future<void> _setAttendance(Appointment appointment, String status) async {
    final label = status == 'completed' ? 'Gittim' : status == 'not_attended'
        ? 'Gitmedim' : 'Planlandı durumuna geri al';
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Randevu durumu'),
        content: Text('${appointment.title}: "$label" işlemi uygulansın mı?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx,false),child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx,true),child: const Text('Onayla')),
        ],
      ),
    );
    if (confirm != true) return;
    try {
      await _service.setAttendanceStatus(appointment,status);
      if (mounted) setState(_load);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Randevu durumu güncellenemedi.')),
      );
      }
    }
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

  Widget _appointmentCard(Appointment appointment, {bool isOffline = false}) {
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
        trailing: isOffline
            ? const Tooltip(
                message: 'Çevrimdışı düzenleme kapalı',
                child: Icon(Icons.lock_outline),
              )
            : PopupMenuButton<String>(
                tooltip: 'Randevu seçenekleri',
                onSelected: (value) {
                  if (value == 'edit') {
                    _openForm(appointment: appointment);
                  }

                  if (value == 'cancel') {
                    _cancel(appointment);
                  }
                  if (value == 'attended' || value == 'not_attended' || value == 'scheduled') {
                    _setAttendance(appointment,value == 'attended' ? 'completed' : value);
                  }
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'edit', child: Text('Düzenle')),
                  if (appointment.status == 'scheduled' &&
                      !appointment.appointmentAt.toLocal().isAfter(DateTime.now())) ...[
                    const PopupMenuItem(value: 'attended', child: Text('Gittim')),
                    const PopupMenuItem(value: 'not_attended', child: Text('Gitmedim')),
                  ],
                  if (appointment.status == 'completed' || appointment.status == 'not_attended')
                    const PopupMenuItem(value: 'scheduled', child: Text('Durumu geri al')),
                  if (appointment.status == 'scheduled')
                    const PopupMenuItem(
                      value: 'cancel',
                      child: Text('İptal Et'),
                    ),
                ],
              ),
      ),
    );
  }

  Future<void> _refresh() async {
    setState(_load);
    try {
      await _future;
    } catch (_) {
      // FutureBuilder hata ekranını gösterecek.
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
    return FutureBuilder<AppointmentListResult>(
      future: _future,
      builder: (context, snapshot) {
        final result = snapshot.data;
        final isOffline = result?.isOffline ?? false;
        final appointments = result?.appointments ?? <Appointment>[];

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
                    'Randevular yüklenemedi. Bağlantıyı kontrol edin. '
                    'Bu hesap için kayıtlı bir çevrimdışı liste olmayabilir.',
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
                            'Randevular değişmiş olabilir; son durumu bağlantı '
                            'geldiğinde doğrulayın.',
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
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
                  ...upcoming.map(
                    (a) => _appointmentCard(a, isOffline: isOffline),
                  ),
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
                  ...history.map(
                    (a) => _appointmentCard(a, isOffline: isOffline),
                  ),
                const SizedBox(height: 80),
              ],
            ),
          );
        }

        return Scaffold(
          appBar: AppBar(title: const Text('Randevular')),
          floatingActionButton: snapshot.hasData && !isOffline
              ? FloatingActionButton.extended(
                  onPressed: () => _openForm(),
                  icon: const Icon(Icons.add),
                  label: const Text('Randevu Ekle'),
                )
              : null,
          body: body,
        );
      },
    );
  }
}
