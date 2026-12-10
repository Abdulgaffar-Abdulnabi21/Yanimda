import 'package:flutter/material.dart';

import '../models/medication_models.dart';
import '../services/medication_service.dart';

class MedicationFormPage extends StatefulWidget {
  final Medication? medication;

  const MedicationFormPage({super.key, this.medication});

  @override
  State<MedicationFormPage> createState() => _MedicationFormPageState();
}

class _MedicationFormPageState extends State<MedicationFormPage> {
  final _formKey = GlobalKey<FormState>();

  final MedicationService _service = MedicationService();

  late final TextEditingController _nameController;
  late final TextEditingController _dosageController;
  late final TextEditingController _instructionsController;

  DateTime? _startDate;
  DateTime? _endDate;

  bool _isActive = true;
  bool _isSaving = false;

  bool get _isEditing => widget.medication != null;

  @override
  void initState() {
    super.initState();

    final medication = widget.medication;

    _nameController = TextEditingController(text: medication?.name ?? '');

    _dosageController = TextEditingController(text: medication?.dosage ?? '');

    _instructionsController = TextEditingController(
      text: medication?.instructions ?? '',
    );

    _startDate = medication?.startDate;
    _endDate = medication?.endDate;
    _isActive = medication?.isActive ?? true;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
    _instructionsController.dispose();

    super.dispose();
  }

  String _formatDate(DateTime? date) {
    if (date == null) {
      return 'Seçilmedi';
    }

    final day = date.day.toString().padLeft(2, '0');
    final month = date.month.toString().padLeft(2, '0');

    return '$day.$month.${date.year}';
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

  String? _nullIfEmpty(String value) {
    final trimmed = value.trim();

    return trimmed.isEmpty ? null : trimmed;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }

    if (_startDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Başlangıç tarihini seçin.')),
      );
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

    setState(() {
      _isSaving = true;
    });

    try {
      if (_isEditing) {
        await _service.updateMedication(
          medicationId: widget.medication!.id,
          name: _nameController.text.trim(),
          dosage: _nullIfEmpty(_dosageController.text),
          instructions: _nullIfEmpty(_instructionsController.text),
          startDate: _startDate,
          endDate: _endDate,
          isActive: _isActive,
        );
      } else {
        await _service.createMedication(
          name: _nameController.text.trim(),
          dosage: _nullIfEmpty(_dosageController.text),
          instructions: _nullIfEmpty(_instructionsController.text),
          startDate: _startDate,
          endDate: _endDate,
        );
      }

      if (!mounted) return;

      Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('İlaç kaydedilemedi.')));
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
      appBar: AppBar(title: Text(_isEditing ? 'İlacı Düzenle' : 'Yeni İlaç')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            TextFormField(
              controller: _nameController,
              decoration: const InputDecoration(
                labelText: 'İlaç adı',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().length < 2) {
                  return 'İlaç adı en az 2 karakter olmalı.';
                }

                return null;
              },
            ),

            const SizedBox(height: 16),

            TextFormField(
              controller: _dosageController,
              decoration: const InputDecoration(
                labelText: 'Doz bilgisi',
                hintText: 'Örn. 1 tablet',
                border: OutlineInputBorder(),
              ),
              validator: (value) => (value == null || value.trim().length < 2)
                  ? 'Doz bilgisini yazın (örn. 1 tablet).' : null,
            ),

            const SizedBox(height: 16),

            TextFormField(
              controller: _instructionsController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'Kullanım notu',
                hintText: 'Örn. Yemekten sonra',
                border: OutlineInputBorder(),
              ),
            ),

            const SizedBox(height: 20),

            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Başlangıç tarihi'),
              subtitle: Text(_formatDate(_startDate)),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_startDate != null)
                    IconButton(
                      tooltip: 'Başlangıç tarihini temizle',
                      onPressed: () {
                        setState(() {
                          _startDate = null;
                        });
                      },
                      icon: const Icon(Icons.clear),
                    ),
                  IconButton(
                    tooltip: 'Başlangıç tarihini seç',
                    onPressed: _pickStartDate,
                    icon: const Icon(Icons.calendar_month),
                  ),
                ],
              ),
            ),

            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Bitiş tarihi'),
              subtitle: Text(_formatDate(_endDate)),
              trailing: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_endDate != null)
                    IconButton(
                      tooltip: 'Bitiş tarihini temizle',
                      onPressed: () {
                        setState(() {
                          _endDate = null;
                        });
                      },
                      icon: const Icon(Icons.clear),
                    ),
                  IconButton(
                    tooltip: 'Bitiş tarihini seç',
                    onPressed: _pickEndDate,
                    icon: const Icon(Icons.calendar_month),
                  ),
                ],
              ),
            ),

            if (_isEditing)
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('İlaç aktif'),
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
                    : Text(_isEditing ? 'Kaydet' : 'İlaç Ekle'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
