import 'package:flutter/material.dart';

import '../models/wellness_models.dart';
import '../services/wellness_service.dart';

class WellnessFormPage extends StatefulWidget {
  final WellnessKind kind;
  final DateTime selectedDay;
  final WellnessEntry? entry;

  const WellnessFormPage({
    super.key,
    required this.kind,
    required this.selectedDay,
    this.entry,
  });

  @override
  State<WellnessFormPage> createState() => _WellnessFormPageState();
}

class _WellnessFormPageState extends State<WellnessFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _service = WellnessService();
  final _description = TextEditingController();
  final _note = TextEditingController();
  final _duration = TextEditingController();
  final _systolic = TextEditingController();
  final _diastolic = TextEditingController();
  final _pulse = TextEditingController();
  final _weight = TextEditingController();

  late String _type;
  late String _mood;
  late DateTime _recordedAt;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final d = widget.entry?.data;
    final now = DateTime.now();
    _recordedAt =
        widget.entry?.recordedAt ??
        DateTime(
          widget.selectedDay.year,
          widget.selectedDay.month,
          widget.selectedDay.day,
          now.hour,
          now.minute,
        );
    _type =
        (d?[widget.kind == WellnessKind.meal ? 'meal_type' : 'activity_type']
            as String?) ??
        (widget.kind == WellnessKind.meal ? 'breakfast' : 'walking');
    _mood = (d?['mood'] as String?) ?? 'neutral';
    _description.text = (d?['description'] ?? '').toString();
    _note.text = (d?['note'] ?? '').toString();
    _duration.text = (d?['duration_minutes'] ?? '').toString();
    _systolic.text = (d?['systolic'] ?? '').toString();
    _diastolic.text = (d?['diastolic'] ?? '').toString();
    _pulse.text = (d?['pulse'] ?? '').toString();
    _weight.text = (d?['weight_kg'] ?? '').toString();
  }

  @override
  void dispose() {
    for (final controller in [
      _description,
      _note,
      _duration,
      _systolic,
      _diastolic,
      _pulse,
      _weight,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  String? _optional(String value) => value.trim().isEmpty ? null : value.trim();
  int? _asInt(String value) => int.tryParse(value.trim());
  double? _asDouble(String value) =>
      double.tryParse(value.trim().replaceAll(',', '.'));

  Future<void> _pickDateTime() async {
    final date = await showDatePicker(
      context: context,
      initialDate: _recordedAt,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (date == null || !mounted) return;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(_recordedAt),
    );
    if (time == null || !mounted) return;
    setState(() {
      _recordedAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
    });
  }

  Map<String, dynamic>? _payload() {
    final result = <String, dynamic>{
      'recorded_at': _recordedAt.toUtc().toIso8601String(),
    };
    switch (widget.kind) {
      case WellnessKind.meal:
        result.addAll({
          'meal_type': _type,
          'description': _description.text.trim(),
          'note': _optional(_note.text),
        });
      case WellnessKind.activity:
        final minutes = _asInt(_duration.text);
        if (minutes == null || minutes < 1 || minutes > 1440) return null;
        result.addAll({
          'activity_type': _type,
          'duration_minutes': minutes,
          'note': _optional(_note.text),
        });
      case WellnessKind.journal:
        result.addAll({'mood': _mood, 'note': _note.text.trim()});
      case WellnessKind.vital:
        int? readNumber(TextEditingController controller) {
          if (controller.text.trim().isEmpty) return null;
          return _asInt(controller.text);
        }
        final sys = readNumber(_systolic);
        final dia = readNumber(_diastolic);
        final pulse = readNumber(_pulse);
        final weight = _weight.text.trim().isEmpty
            ? null
            : _asDouble(_weight.text);
        if ((sys == null) != (dia == null)) return null;
        if (sys == null && pulse == null && weight == null) return null;
        if ([
          _systolic,
          _diastolic,
          _pulse,
        ].any((c) => c.text.trim().isNotEmpty && _asInt(c.text) == null)) {
          return null;
        }
        if (_weight.text.trim().isNotEmpty && weight == null) return null;
        result.addAll({
          'systolic': sys,
          'diastolic': dia,
          'pulse': pulse,
          'weight_kg': weight,
          'note': _optional(_note.text),
        });
    }
    return result;
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    final payload = _payload();
    if (payload == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Lütfen değerleri kontrol et. Tansiyon için iki sayı birlikte girilmeli.',
          ),
        ),
      );
      return;
    }
    setState(() => _saving = true);
    try {
      await _service.save(
        kind: widget.kind,
        payload: payload,
        id: widget.entry?.id,
      );
      if (!mounted) return;
      Navigator.pop(context, true);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Kayıt kaydedilemedi. Alanları ve bağlantıyı kontrol et.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = false,
    bool number = false,
    bool integer = false,
    int lines = 1,
    int? maxLength,
    double? minValue,
    double? maxValue,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        keyboardType: number
            ? TextInputType.numberWithOptions(decimal: !integer)
            : TextInputType.text,
        maxLines: lines,
        maxLength: maxLength,
        style: const TextStyle(fontSize: 18),
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
          contentPadding: const EdgeInsets.all(18),
        ),
        validator: (value) {
          final v = (value ?? '').trim();
          if (v.isEmpty) return required ? 'Bu alan zorunlu' : null;
          if (maxLength != null && v.length > maxLength) {
            return 'En fazla $maxLength karakter girilebilir';
          }
          if (number) {
            final parsed = integer ? int.tryParse(v)?.toDouble() : _asDouble(v);
            if (parsed == null || !parsed.isFinite) {
              return 'Geçerli bir sayı girin';
            }
            if (minValue != null && parsed < minValue) {
              return 'En az $minValue olmalı';
            }
            if (maxValue != null && parsed > maxValue) {
              return 'En fazla $maxValue olmalı';
            }
          }
          return null;
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final kind = widget.kind;
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '${kind.title} ${widget.entry == null ? 'Ekle' : 'Düzenle'}',
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(18),
          children: [
            Card(
              child: ListTile(
                leading: const Icon(Icons.event),
                title: const Text('Kayıt zamanı'),
                subtitle: Text(
                  '${_recordedAt.day.toString().padLeft(2, '0')}.${_recordedAt.month.toString().padLeft(2, '0')}.${_recordedAt.year}  ${_recordedAt.hour.toString().padLeft(2, '0')}:${_recordedAt.minute.toString().padLeft(2, '0')}',
                ),
                trailing: const Icon(Icons.edit_calendar),
                onTap: _pickDateTime,
              ),
            ),
            const SizedBox(height: 18),
            if (kind == WellnessKind.meal) ...[
              DropdownButtonFormField<String>(
                initialValue: _type,
                decoration: const InputDecoration(
                  labelText: 'Öğün',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'breakfast', child: Text('Kahvaltı')),
                  DropdownMenuItem(value: 'lunch', child: Text('Öğle yemeği')),
                  DropdownMenuItem(
                    value: 'dinner',
                    child: Text('Akşam yemeği'),
                  ),
                  DropdownMenuItem(value: 'snack', child: Text('Ara öğün')),
                ],
                onChanged: (value) => setState(() => _type = value ?? _type),
              ),
              const SizedBox(height: 14),
              _field(
                _description,
                'Ne yedin?',
                required: true,
                lines: 2,
                maxLength: 500,
              ),
              _field(_note, 'Not (isteğe bağlı)', lines: 3, maxLength: 2000),
            ],
            if (kind == WellnessKind.activity) ...[
              DropdownButtonFormField<String>(
                initialValue: _type,
                decoration: const InputDecoration(
                  labelText: 'Aktivite',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'walking', child: Text('Yürüyüş')),
                  DropdownMenuItem(value: 'exercise', child: Text('Egzersiz')),
                  DropdownMenuItem(value: 'stretching', child: Text('Esneme')),
                  DropdownMenuItem(value: 'other', child: Text('Diğer')),
                ],
                onChanged: (value) => setState(() => _type = value ?? _type),
              ),
              const SizedBox(height: 14),
              _field(
                _duration,
                'Süre (dakika)',
                required: true,
                number: true,
                integer: true,
                minValue: 1,
                maxValue: 1440,
              ),
              _field(_note, 'Not (isteğe bağlı)', lines: 3, maxLength: 2000),
            ],
            if (kind == WellnessKind.journal) ...[
              DropdownButtonFormField<String>(
                initialValue: _mood,
                decoration: const InputDecoration(
                  labelText: 'Bugün nasıl hissediyorsun?',
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'good', child: Text('İyi')),
                  DropdownMenuItem(value: 'neutral', child: Text('Normal')),
                  DropdownMenuItem(value: 'low', child: Text('Pek iyi değil')),
                ],
                onChanged: (value) => setState(() => _mood = value ?? _mood),
              ),
              const SizedBox(height: 14),
              _field(
                _note,
                'Günlük notu',
                required: true,
                lines: 5,
                maxLength: 4000,
              ),
            ],
            if (kind == WellnessKind.vital) ...[
              const Text(
                'Ölçümleri yalnızca kaydediyoruz; tıbbi değerlendirme yapılmaz.',
              ),
              const SizedBox(height: 16),
              _field(
                _systolic,
                'Büyük tansiyon (mmHg)',
                number: true,
                integer: true,
                minValue: 1,
                maxValue: 400,
              ),
              _field(
                _diastolic,
                'Küçük tansiyon (mmHg)',
                number: true,
                integer: true,
                minValue: 1,
                maxValue: 300,
              ),
              _field(
                _pulse,
                'Nabız (atım/dk)',
                number: true,
                integer: true,
                minValue: 1,
                maxValue: 300,
              ),
              _field(
                _weight,
                'Kilo (kg)',
                number: true,
                minValue: 0.01,
                maxValue: 500,
              ),
              _field(_note, 'Not (isteğe bağlı)', lines: 3, maxLength: 2000),
            ],
            const SizedBox(height: 18),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 54),
              child: FilledButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const CircularProgressIndicator()
                    : const Text('Kaydet'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
