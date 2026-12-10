import 'package:flutter/material.dart';

import '../models/appointment_models.dart';
import '../services/appointment_service.dart';

class AppointmentFormPage extends StatefulWidget {
  final Appointment? appointment;

  const AppointmentFormPage({super.key, this.appointment});

  @override
  State<AppointmentFormPage> createState() => _AppointmentFormPageState();
}

class _AppointmentFormPageState extends State<AppointmentFormPage> {
  final _formKey = GlobalKey<FormState>();

  final AppointmentService _service = AppointmentService();

  late final TextEditingController _titleController;

  late final TextEditingController _hospitalController;

  late final TextEditingController _departmentController;

  late final TextEditingController _doctorController;

  late final TextEditingController _addressController;

  late final TextEditingController _notesController;

  late DateTime _appointmentAt;

  int _reminderMinutes = 60;
  String _status = 'scheduled';
  bool _isSaving = false;

  bool get _isEditing => widget.appointment != null;

  @override
  void initState() {
    super.initState();

    final appointment = widget.appointment;

    _titleController = TextEditingController(text: appointment?.title ?? '');

    _hospitalController = TextEditingController(
      text: appointment?.hospitalName ?? '',
    );

    _departmentController = TextEditingController(
      text: appointment?.department ?? '',
    );

    _doctorController = TextEditingController(
      text: appointment?.doctorName ?? '',
    );

    _addressController = TextEditingController(
      text: appointment?.address ?? '',
    );

    _notesController = TextEditingController(text: appointment?.notes ?? '');

    _appointmentAt =
        appointment?.appointmentAt.toLocal() ??
        DateTime.now().add(const Duration(hours: 1));

    _reminderMinutes = appointment?.reminderMinutesBefore ?? 60;

    _status = appointment?.status ?? 'scheduled';
  }

  @override
  void dispose() {
    _titleController.dispose();
    _hospitalController.dispose();
    _departmentController.dispose();
    _doctorController.dispose();
    _addressController.dispose();
    _notesController.dispose();

    super.dispose();
  }

  String? _nullIfEmpty(String value) {
    final trimmed = value.trim();

    return trimmed.isEmpty ? null : trimmed;
  }

  String _dateTimeText() {
    final day = _appointmentAt.day.toString().padLeft(2, '0');

    final month = _appointmentAt.month.toString().padLeft(2, '0');

    final hour = _appointmentAt.hour.toString().padLeft(2, '0');

    final minute = _appointmentAt.minute.toString().padLeft(2, '0');

    return '$day.$month.${_appointmentAt.year} '
        '$hour:$minute';
  }

  Future<void> _pickDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _appointmentAt,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (selected == null) return;

    setState(() {
      _appointmentAt = DateTime(
        selected.year,
        selected.month,
        selected.day,
        _appointmentAt.hour,
        _appointmentAt.minute,
      );
    });
  }

  Future<void> _pickTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_appointmentAt),
    );

    if (selected == null) return;

    setState(() {
      _appointmentAt = DateTime(
        _appointmentAt.year,
        _appointmentAt.month,
        _appointmentAt.day,
        selected.hour,
        selected.minute,
      );
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      if (_isEditing) {
        await _service.updateAppointment(
          appointmentId: widget.appointment!.id,
          title: _titleController.text.trim(),
          hospitalName: _nullIfEmpty(_hospitalController.text),
          department: _nullIfEmpty(_departmentController.text),
          doctorName: _nullIfEmpty(_doctorController.text),
          appointmentAt: _appointmentAt,
          address: _nullIfEmpty(_addressController.text),
          notes: _nullIfEmpty(_notesController.text),
          reminderMinutesBefore: _reminderMinutes,
          status: _status,
        );
      } else {
        await _service.createAppointment(
          title: _titleController.text.trim(),
          hospitalName: _nullIfEmpty(_hospitalController.text),
          department: _nullIfEmpty(_departmentController.text),
          doctorName: _nullIfEmpty(_doctorController.text),
          appointmentAt: _appointmentAt,
          address: _nullIfEmpty(_addressController.text),
          notes: _nullIfEmpty(_notesController.text),
          reminderMinutesBefore: _reminderMinutes,
        );
      }

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Randevu kaydedilemedi.')));
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditing ? 'Randevuyu Düzenle' : 'Yeni Randevu'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Randevu başlığı',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Başlık zorunludur.';
                }

                return null;
              },
            ),

            const SizedBox(height: 14),

            TextFormField(
              controller: _hospitalController,
              decoration: const InputDecoration(
                labelText: 'Hastane',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 14),

            TextFormField(
              controller: _departmentController,
              decoration: const InputDecoration(
                labelText: 'Bölüm',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 14),

            TextFormField(
              controller: _doctorController,
              decoration: const InputDecoration(
                labelText: 'Doktor',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 20),

            Card(
              child: ListTile(
                title: const Text('Randevu zamanı'),
                subtitle: Text(_dateTimeText()),
                trailing: Wrap(
                  children: [
                    IconButton(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_month),
                    ),
                    IconButton(
                      tooltip: 'Saat seç',
                      onPressed: _pickTime,
                      icon: const Icon(Icons.access_time),
                    ),
                  ],
                ),
              ),
            ),

            const SizedBox(height: 14),

            TextFormField(
              controller: _addressController,
              decoration: const InputDecoration(
                labelText: 'Adres',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 14),

            TextFormField(
              controller: _notesController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Notlar',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 14),

            DropdownButtonFormField<int>(
              initialValue: _reminderMinutes,
              decoration: const InputDecoration(
                labelText: 'Hatırlatma zamanı',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 15, child: Text('15 dakika önce')),
                DropdownMenuItem(value: 30, child: Text('30 dakika önce')),
                DropdownMenuItem(value: 60, child: Text('1 saat önce')),
                DropdownMenuItem(value: 1440, child: Text('1 gün önce')),
              ],
              onChanged: (value) {
                if (value == null) return;

                setState(() {
                  _reminderMinutes = value;
                });
              },
            ),

            if (_isEditing) ...[
              const SizedBox(height: 14),

              DropdownButtonFormField<String>(
                initialValue: _status,
                decoration: const InputDecoration(
                  labelText: 'Randevu durumu',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(
                    value: 'scheduled',
                    child: Text('Planlandı'),
                  ),
                  DropdownMenuItem(
                    value: 'completed',
                    child: Text('Tamamlandı'),
                  ),
                  DropdownMenuItem(
                    value: 'cancelled',
                    child: Text('İptal edildi'),
                  ),
                ],
                onChanged: (value) {
                  if (value == null) return;

                  setState(() {
                    _status = value;
                  });
                },
              ),
            ],

            const SizedBox(height: 24),

            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: FilledButton(
                onPressed: _isSaving ? null : _save,
                child: _isSaving
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Text('Kaydet'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
