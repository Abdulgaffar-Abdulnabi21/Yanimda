import '../models/appointment_models.dart';
import 'api_client.dart';
import 'reminder_sync_service.dart';

class AppointmentService {
  final ApiClient _apiClient = ApiClient();

  Future<void> _syncRemindersSafely() async {
    try {
      await ReminderSyncService.instance.syncAll();
    } catch (_) {}
  }

  Future<List<Appointment>> getAppointments() async {
    final response = await _apiClient.dio.get('/appointments');

    return (response.data as List)
        .map(
          (item) =>
              Appointment.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  Future<Appointment> createAppointment({
    required String title,
    String? hospitalName,
    String? department,
    String? doctorName,
    required DateTime appointmentAt,
    String? address,
    String? notes,
    int? reminderMinutesBefore = 60,
  }) async {
    final response = await _apiClient.dio.post(
      '/appointments',
      data: {
        'title': title,
        'hospital_name': hospitalName,
        'department': department,
        'doctor_name': doctorName,
        'appointment_at': appointmentAt.toUtc().toIso8601String(),
        'address': address,
        'notes': notes,
        'reminder_minutes_before': reminderMinutesBefore,
      },
    );

    final appointment = Appointment.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );

    await _syncRemindersSafely();

    return appointment;
  }

  Future<Appointment> updateAppointment({
    required String appointmentId,
    required String title,
    String? hospitalName,
    String? department,
    String? doctorName,
    required DateTime appointmentAt,
    String? address,
    String? notes,
    int? reminderMinutesBefore,
    required String status,
  }) async {
    final response = await _apiClient.dio.put(
      '/appointments/$appointmentId',
      data: {
        'title': title,
        'hospital_name': hospitalName,
        'department': department,
        'doctor_name': doctorName,
        'appointment_at': appointmentAt.toUtc().toIso8601String(),
        'address': address,
        'notes': notes,
        'reminder_minutes_before': reminderMinutesBefore,
        'status': status,
      },
    );

    final appointment = Appointment.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );

    await _syncRemindersSafely();

    return appointment;
  }

  Future<void> cancelAppointment(String appointmentId) async {
    await _apiClient.dio.delete('/appointments/$appointmentId');

    await _syncRemindersSafely();
  }
}
