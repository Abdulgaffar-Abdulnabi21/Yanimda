import '../models/medication_models.dart';
import 'api_client.dart';
import 'reminder_sync_service.dart';

class MedicationService {
  final ApiClient _apiClient = ApiClient();

  String _dateOnly(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');

    final month = date.month.toString().padLeft(2, '0');

    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  Future<void> _syncRemindersSafely() async {
    try {
      await ReminderSyncService.instance.syncAll();
    } catch (_) {}
  }

  Future<List<Medication>> getMedications() async {
    final response = await _apiClient.dio.get('/medications');

    return (response.data as List)
        .map(
          (item) => Medication.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  Future<Medication> createMedication({
    required String name,
    String? dosage,
    String? instructions,
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    final response = await _apiClient.dio.post(
      '/medications',
      data: {
        'name': name,
        'dosage': dosage,
        'instructions': instructions,
        'start_date': startDate != null ? _dateOnly(startDate) : null,
        'end_date': endDate != null ? _dateOnly(endDate) : null,
      },
    );

    final medication = Medication.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );

    await _syncRemindersSafely();

    return medication;
  }

  Future<Medication> updateMedication({
    required String medicationId,
    required String name,
    String? dosage,
    String? instructions,
    DateTime? startDate,
    DateTime? endDate,
    required bool isActive,
  }) async {
    final response = await _apiClient.dio.put(
      '/medications/$medicationId',
      data: {
        'name': name,
        'dosage': dosage,
        'instructions': instructions,
        'start_date': startDate != null ? _dateOnly(startDate) : null,
        'end_date': endDate != null ? _dateOnly(endDate) : null,
        'is_active': isActive,
      },
    );

    final medication = Medication.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );

    await _syncRemindersSafely();

    return medication;
  }

  Future<void> deactivateMedication(String medicationId) async {
    await _apiClient.dio.delete('/medications/$medicationId');

    await _syncRemindersSafely();
  }

  Future<List<MedicationSchedule>> getSchedules(String medicationId) async {
    final response = await _apiClient.dio.get(
      '/medications/$medicationId/schedules',
    );

    return (response.data as List)
        .map(
          (item) => MedicationSchedule.fromJson(
            Map<String, dynamic>.from(item as Map),
          ),
        )
        .toList();
  }

  Future<MedicationSchedule> createSchedule({
    required String medicationId,
    required String timeOfDay,
    List<int>? daysOfWeek,
  }) async {
    final response = await _apiClient.dio.post(
      '/medications/$medicationId/schedules',
      data: {'time_of_day': timeOfDay, 'days_of_week': daysOfWeek},
    );

    final schedule = MedicationSchedule.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );

    await _syncRemindersSafely();

    return schedule;
  }

  Future<MedicationSchedule> updateSchedule({
    required String scheduleId,
    required String timeOfDay,
    List<int>? daysOfWeek,
    required bool isActive,
  }) async {
    final response = await _apiClient.dio.put(
      '/medications/schedules/$scheduleId',
      data: {
        'time_of_day': timeOfDay,
        'days_of_week': daysOfWeek,
        'is_active': isActive,
      },
    );

    final schedule = MedicationSchedule.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );

    await _syncRemindersSafely();

    return schedule;
  }

  Future<void> deactivateSchedule(String scheduleId) async {
    await _apiClient.dio.delete('/medications/schedules/$scheduleId');

    await _syncRemindersSafely();
  }
}
