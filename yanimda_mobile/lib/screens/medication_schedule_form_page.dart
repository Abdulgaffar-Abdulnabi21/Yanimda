import 'package:flutter/material.dart';

import '../models/medication_models.dart';
import '../services/medication_service.dart';

class MedicationScheduleFormPage extends StatefulWidget {
  final String medicationId;
  final MedicationSchedule? schedule;

  const MedicationScheduleFormPage({
    super.key,
    required this.medicationId,
    this.schedule,
  });

  @override
  State<MedicationScheduleFormPage> createState() =>
      _MedicationScheduleFormPageState();
}

class _MedicationScheduleFormPageState
    extends State<MedicationScheduleFormPage> {
  final MedicationService _service = MedicationService();

  TimeOfDay? _time;
  bool _everyDay = true;
  bool _isActive = true;
  bool _isSaving = false;

  final Set<int> _selectedDays = {};

  static const _days = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];

  bool get _isEditing => widget.schedule != null;

  @override
  void initState() {
    super.initState();

    final schedule = widget.schedule;

    if (schedule != null) {
      final parts = schedule.timeOfDay.split(':');

      _time = TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));

      _everyDay = schedule.daysOfWeek == null;

      if (schedule.daysOfWeek != null) {
        _selectedDays.addAll(schedule.daysOfWeek!);
      }

      _isActive = schedule.isActive;
    }
  }

  Future<void> _pickTime() async {
    final selected = await showTimePicker(
      context: context,
      initialTime: _time ?? TimeOfDay.now(),
    );

    if (selected == null) return;

    setState(() {
      _time = selected;
    });
  }

  String _timeForApi() {
    final hour = _time!.hour.toString().padLeft(2, '0');

    final minute = _time!.minute.toString().padLeft(2, '0');

    return '$hour:$minute:00';
  }

  Future<void> _save() async {
    if (_time == null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Bir ilaç saati seçin.')));

      return;
    }

    if (!_everyDay && _selectedDays.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('En az bir gün seçin.')));

      return;
    }

    final days = _everyDay ? null : (_selectedDays.toList()..sort());

    setState(() {
      _isSaving = true;
    });

    try {
      if (_isEditing) {
        await _service.updateSchedule(
          scheduleId: widget.schedule!.id,
          timeOfDay: _timeForApi(),
          daysOfWeek: days,
          isActive: _isActive,
        );
      } else {
        await _service.createSchedule(
          medicationId: widget.medicationId,
          timeOfDay: _timeForApi(),
          daysOfWeek: days,
        );
      }

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('İlaç saati kaydedilemedi.')),
      );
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
        title: Text(_isEditing ? 'Saati Düzenle' : 'İlaç Saati Ekle'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          ListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('İlaç saati'),
            subtitle: Text(
              _time == null ? 'Seçilmedi' : _time!.format(context),
            ),
            trailing: FilledButton(
              onPressed: _pickTime,
              child: const Text('Saat Seç'),
            ),
          ),

          const Divider(),

          SwitchListTile(
            contentPadding: EdgeInsets.zero,
            title: const Text('Her gün'),
            subtitle: const Text('Kapalıysa belirli günleri seçebilirsiniz.'),
            value: _everyDay,
            onChanged: (value) {
              setState(() {
                _everyDay = value;
              });
            },
          ),

          if (!_everyDay) ...[
            const SizedBox(height: 12),

            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: List.generate(_days.length, (index) {
                return FilterChip(
                  label: Text(_days[index]),
                  selected: _selectedDays.contains(index),
                  onSelected: (selected) {
                    setState(() {
                      if (selected) {
                        _selectedDays.add(index);
                      } else {
                        _selectedDays.remove(index);
                      }
                    });
                  },
                );
              }),
            ),
          ],

          if (_isEditing) ...[
            const SizedBox(height: 20),

            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Program aktif'),
              value: _isActive,
              onChanged: (value) {
                setState(() {
                  _isActive = value;
                });
              },
            ),
          ],

          const SizedBox(height: 32),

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
    );
  }
}
