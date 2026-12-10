import 'package:flutter/material.dart';

import '../models/task_models.dart';
import '../services/task_service.dart';

class TaskFormPage extends StatefulWidget {
  final TaskItem? task;

  const TaskFormPage({super.key, this.task});

  @override
  State<TaskFormPage> createState() => _TaskFormPageState();
}

class _TaskFormPageState extends State<TaskFormPage> {
  final _formKey = GlobalKey<FormState>();

  final TaskService _service = TaskService();

  late final TextEditingController _titleController;

  late final TextEditingController _descriptionController;

  TimeOfDay? _time;
  DateTime? _startDate;
  DateTime? _endDate;

  bool _everyDay = true;
  bool _isActive = true;
  bool _isSaving = false;

  final Set<int> _selectedDays = {};

  static const _days = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];

  bool get _isEditing => widget.task != null;

  @override
  void initState() {
    super.initState();

    final task = widget.task;

    _titleController = TextEditingController(text: task?.title ?? '');

    _descriptionController = TextEditingController(
      text: task?.description ?? '',
    );

    if (task?.timeOfDay != null) {
      final parts = task!.timeOfDay!.split(':');

      _time = TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
    }

    _startDate = task?.startDate;
    _endDate = task?.endDate;

    _everyDay = task?.daysOfWeek == null;

    if (task?.daysOfWeek != null) {
      _selectedDays.addAll(task!.daysOfWeek!);
    }

    _isActive = task?.isActive ?? true;
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();

    super.dispose();
  }

  String? _nullIfEmpty(String value) {
    final trimmed = value.trim();

    return trimmed.isEmpty ? null : trimmed;
  }

  String? _timeForApi() {
    if (_time == null) return null;

    final hour = _time!.hour.toString().padLeft(2, '0');

    final minute = _time!.minute.toString().padLeft(2, '0');

    return '$hour:$minute:00';
  }

  String _dateText(DateTime? date) {
    if (date == null) {
      return 'Seçilmedi';
    }

    final day = date.day.toString().padLeft(2, '0');

    final month = date.month.toString().padLeft(2, '0');

    return '$day.$month.${date.year}';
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

  Future<void> _pickStartDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _startDate ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (selected == null) return;

    setState(() {
      _startDate = selected;
    });
  }

  Future<void> _pickEndDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _endDate ?? _startDate ?? DateTime.now(),
      firstDate: _startDate ?? DateTime(2020),
      lastDate: DateTime(2100),
    );

    if (selected == null) return;

    setState(() {
      _endDate = selected;
    });
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_startDate != null &&
        _endDate != null &&
        _endDate!.isBefore(_startDate!)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Bitiş tarihi başlangıç tarihinden önce olamaz.'),
        ),
      );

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
        await _service.updateTask(
          taskId: widget.task!.id,
          title: _titleController.text.trim(),
          description: _nullIfEmpty(_descriptionController.text),
          timeOfDay: _timeForApi(),
          startDate: _startDate,
          endDate: _endDate,
          daysOfWeek: days,
          isActive: _isActive,
        );
      } else {
        await _service.createTask(
          title: _titleController.text.trim(),
          description: _nullIfEmpty(_descriptionController.text),
          timeOfDay: _timeForApi(),
          startDate: _startDate,
          endDate: _endDate,
          daysOfWeek: days,
        );
      }

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Görev kaydedilemedi.')));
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
      appBar: AppBar(title: Text(_isEditing ? 'Görevi Düzenle' : 'Yeni Görev')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _titleController,
              decoration: const InputDecoration(
                labelText: 'Görev',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return 'Görev adı zorunludur.';
                }

                return null;
              },
            ),

            const SizedBox(height: 14),

            TextFormField(
              controller: _descriptionController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Açıklama',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 16),

            Card(
              child: ListTile(
                title: const Text('Saat'),
                subtitle: Text(
                  _time == null ? 'Saat belirtilmedi' : _time!.format(context),
                ),
                trailing: Wrap(
                  children: [
                    if (_time != null)
                      IconButton(
                        tooltip: 'Saati temizle',
                        onPressed: () {
                          setState(() {
                            _time = null;
                          });
                        },
                        icon: const Icon(Icons.clear),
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

            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Her gün'),
              value: _everyDay,
              onChanged: (value) {
                setState(() {
                  _everyDay = value;
                });
              },
            ),

            if (!_everyDay)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: List.generate(
                  _days.length,
                  (index) => FilterChip(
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
                  ),
                ),
              ),

            const SizedBox(height: 14),

            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Başlangıç'),
              subtitle: Text(_dateText(_startDate)),
              trailing: IconButton(
                tooltip: 'Başlangıç tarihini seç',
                onPressed: _pickStartDate,
                icon: const Icon(Icons.calendar_month),
              ),
            ),

            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Bitiş'),
              subtitle: Text(_dateText(_endDate)),
              trailing: IconButton(
                tooltip: 'Bitiş tarihini seç',
                onPressed: _pickEndDate,
                icon: const Icon(Icons.calendar_month),
              ),
            ),

            if (_isEditing)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Görev aktif'),
                value: _isActive,
                onChanged: (value) {
                  setState(() {
                    _isActive = value;
                  });
                },
              ),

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
