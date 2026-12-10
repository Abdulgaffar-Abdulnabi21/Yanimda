import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../models/medication_models.dart';
import 'api_client.dart';
import 'medication_local_cache.dart';
import 'offline_list_cache.dart';
import 'profile_service.dart';
import 'reminder_sync_service.dart';
import 'token_storage.dart';

class MedicationListResult {
  const MedicationListResult({
    required this.medications,
    required this.isOffline,
    this.cachedAt,
  });

  final List<Medication> medications;
  final bool isOffline;
  final DateTime? cachedAt;
}

class MedicationSchedulesResult {
  const MedicationSchedulesResult({
    required this.schedules,
    required this.isOffline,
    this.cachedAt,
  });

  final List<MedicationSchedule> schedules;
  final bool isOffline;
  final DateTime? cachedAt;
}

class MedicationService {
  final ApiClient _apiClient = ApiClient();
  final ProfileService _profileService = ProfileService();
  final TokenStorage _tokenStorage = TokenStorage();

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
    // Mevcut online davranışı koruyoruz: liste önce sunucudan alınır.
    final response = await _apiClient.dio.get('/medications');
    final medications = (response.data as List)
        .map(
          (item) => Medication.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();

    // Önbelleğe yazmadan önce hesap kimliğini sunucudan doğrula.
    // Bu aşamada önbellekten okuma yapılmaz; kimlik doğrulama ve offline
    // oturum açma daha sonra güvenli olarak ayrıca eklenecek.
    try {
      final account = await _profileService.getAccount();
      if (medications.any((medication) => medication.userId != account.id)) {
        debugPrint('İlaç önbelleği atlandı: hesap kimliği uyuşmuyor.');
      } else {
        await MedicationLocalCache.instance.save(
          userId: account.id,
          medications: medications,
        );
        await _tokenStorage.rememberVerifiedUser(account.id);
      }
    } catch (error) {
      // Yerel önbellek hata verse bile mevcut online liste açılabilsin.
      debugPrint('İlaç önbelleği güncellenemedi: $error');
    }

    return medications;
  }

  /// Existing online API remains unchanged. This method is for the
  /// read-only offline medications screen only.
  Future<MedicationListResult> getMedicationsWithSource() async {
    try {
      final medications = await getMedications();
      return MedicationListResult(medications: medications, isOffline: false);
    } on DioException catch (error) {
      if (!_isConnectionFailure(error)) rethrow;
      try {
        final userId = await _tokenStorage.getFreshVerifiedUserId();
        if (userId != null) {
          final cached = await MedicationLocalCache.instance.read(
            userId: userId,
          );
          if (cached != null) {
            final age = DateTime.now().toUtc().difference(
              cached.cachedAt.toUtc(),
            );
            if (!age.isNegative && age <= const Duration(days: 7)) {
              return MedicationListResult(
                medications: cached.medications,
                isOffline: true,
                cachedAt: cached.cachedAt,
              );
            }
          }
        }
      } catch (cacheError) {
        debugPrint('Çevrimdışı ilaç önbelleği okunamadı: $cacheError');
      }
      rethrow;
    }
  }

  static bool _isConnectionFailure(DioException error) =>
      error.type == DioExceptionType.connectionError ||
      error.type == DioExceptionType.connectionTimeout ||
      error.type == DioExceptionType.receiveTimeout ||
      error.type == DioExceptionType.sendTimeout;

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

  Future<void> reactivateMedication(Medication medication) async {
    await updateMedication(
      medicationId: medication.id,
      name: medication.name,
      dosage: medication.dosage,
      instructions: medication.instructions,
      startDate: medication.startDate,
      endDate: medication.endDate,
      isActive: true,
    );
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

  /// Retrieves schedules for a medication. Online data is cached under the
  /// verified owner; only connection failures may fall back to local data.
  /// Offline data never enables adding/changing/deleting schedules.
  Future<MedicationSchedulesResult> getSchedulesWithSource(
    Medication medication,
  ) async {
    final category = OfflineListCache.medicationSchedulesFor(medication.id);
    try {
      final response = await _apiClient.dio.get(
        '/medications/${medication.id}/schedules',
      );
      final rows = (response.data as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList(growable: false);
      final schedules = rows
          .map(MedicationSchedule.fromJson)
          .toList(growable: false);

      if (schedules.any((item) => item.medicationId != medication.id)) {
        throw StateError('İlaç saati kimlikleri uyuşmuyor.');
      }

      try {
        final account = await _profileService.getAccount();
        if (account.id == medication.userId) {
          await OfflineListCache.instance.save(
            userId: account.id,
            category: category,
            entries: rows,
          );
          await _tokenStorage.rememberVerifiedUser(account.id);
        } else {
          debugPrint('İlaç saatleri önbelleği atlandı: hesap uyuşmuyor.');
        }
      } catch (error) {
        debugPrint('İlaç saatleri önbelleğe yazılamadı: $error');
      }
      return MedicationSchedulesResult(
        schedules: schedules,
        isOffline: false,
      );
    } on DioException catch (error) {
      if (!_isConnectionFailure(error)) rethrow;
      try {
        final userId = await _tokenStorage.getFreshVerifiedUserId();
        if (userId == null || userId != medication.userId) {
          throw StateError('Çevrimdışı kullanıcı doğrulanmadı.');
        }
        final cached = await OfflineListCache.instance.read(
          userId: userId,
          category: category,
        );
        if (cached == null) {
          throw StateError('İlaç saatleri önbelleği yok.');
        }
        final age = DateTime.now().toUtc().difference(cached.cachedAt.toUtc());
        if (age.isNegative || age > const Duration(days: 7)) {
          throw StateError('İlaç saatleri önbelleği güncel değil.');
        }
        final schedules = cached.entries
            .map(MedicationSchedule.fromJson)
            .toList(growable: false);
        if (schedules.any((item) => item.medicationId != medication.id)) {
          throw StateError('Önbellekte ilaç saati kimliği uyuşmuyor.');
        }
        return MedicationSchedulesResult(
          schedules: schedules,
          isOffline: true,
          cachedAt: cached.cachedAt,
        );
      } catch (cacheError) {
        debugPrint('İlaç saati önbelleği okunamadı: $cacheError');
        throw error;
      }
    }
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
