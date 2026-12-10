import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../models/appointment_models.dart';
import 'api_client.dart';
import 'offline_list_cache.dart';
import 'profile_service.dart';
import 'token_storage.dart';
import 'reminder_sync_service.dart';

class AppointmentListResult {
  const AppointmentListResult({
    required this.appointments,
    required this.isOffline,
    this.cachedAt,
  });

  final List<Appointment> appointments;
  final bool isOffline;
  final DateTime? cachedAt;
}

class AppointmentService {
  final ApiClient _apiClient = ApiClient();
  final ProfileService _profileService = ProfileService();
  final TokenStorage _tokenStorage = TokenStorage();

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

  /// Online: API yanıtını getirir, doğrulanmış hesaba şifreli önbellek yazar.
  /// Offline: yalnızca bağlantı hatasında, daha önce doğrulanmış hesaba ait
  /// en fazla 7 günlük önbelleği salt okunur olarak döndürür.
  Future<AppointmentListResult> getAppointmentsWithSource() async {
    try {
      final response = await _apiClient.dio.get('/appointments');
      final rows = (response.data as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList(growable: false);
      final items = rows.map(Appointment.fromJson).toList(growable: false);

      try {
        final account = await _profileService.getAccount();
        await OfflineListCache.instance.save(
          userId: account.id,
          category: OfflineListCache.appointments,
          entries: rows,
        );
        await _tokenStorage.rememberVerifiedUser(account.id);
      } catch (cacheError) {
        // Yerel yazma hatası, online listenin açılmasını engellemez.
        debugPrint('Appointments önbelleğe yazılamadı: $cacheError');
      }
      return AppointmentListResult(appointments: items, isOffline: false);
    } on DioException catch (error) {
      if (!_isConnectionFailure(error)) rethrow;
      try {
        final userId = await _tokenStorage.getFreshVerifiedUserId();
        if (userId != null) {
          final cached = await OfflineListCache.instance.read(
            userId: userId,
            category: OfflineListCache.appointments,
          );
          if (cached != null) {
            final age = DateTime.now().toUtc().difference(
              cached.cachedAt.toUtc(),
            );
            if (!age.isNegative && age <= const Duration(days: 7)) {
              return AppointmentListResult(
                appointments: cached.entries
                    .map(Appointment.fromJson)
                    .toList(growable: false),
                isOffline: true,
                cachedAt: cached.cachedAt,
              );
            }
          }
        }
      } catch (cacheError) {
        debugPrint('Appointments önbellekten okunamadı: $cacheError');
      }
      rethrow;
    }
  }

  static bool _isConnectionFailure(DioException error) =>
      error.type == DioExceptionType.connectionError ||
      error.type == DioExceptionType.connectionTimeout ||
      error.type == DioExceptionType.receiveTimeout ||
      error.type == DioExceptionType.sendTimeout;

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

  Future<Appointment> setAttendanceStatus(Appointment appointment, String status) async {
    final response = await _apiClient.dio.put(
      '/appointments/${appointment.id}', data: {'status': status},
    );
    final updated = Appointment.fromJson(Map<String, dynamic>.from(response.data as Map));
    await _syncRemindersSafely();
    return updated;
  }

  Future<void> cancelAppointment(String appointmentId) async {
    await _apiClient.dio.delete('/appointments/$appointmentId');

    await _syncRemindersSafely();
  }
}
