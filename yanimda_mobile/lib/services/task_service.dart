import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../models/task_models.dart';
import 'api_client.dart';
import 'offline_list_cache.dart';
import 'profile_service.dart';
import 'token_storage.dart';
import 'reminder_sync_service.dart';

class TaskListResult {
  const TaskListResult({
    required this.tasks,
    required this.isOffline,
    this.cachedAt,
  });

  final List<TaskItem> tasks;
  final bool isOffline;
  final DateTime? cachedAt;
}

class TaskService {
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

  Future<List<TaskItem>> getTasks() async {
    final response = await _apiClient.dio.get('/tasks');

    return (response.data as List)
        .map(
          (item) => TaskItem.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  /// Online: API yanıtını getirir, doğrulanmış hesaba şifreli önbellek yazar.
  /// Offline: yalnızca bağlantı hatasında, daha önce doğrulanmış hesaba ait
  /// en fazla 7 günlük önbelleği salt okunur olarak döndürür.
  Future<TaskListResult> getTasksWithSource() async {
    try {
      final response = await _apiClient.dio.get('/tasks');
      final rows = (response.data as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList(growable: false);
      final items = rows.map(TaskItem.fromJson).toList(growable: false);

      try {
        final account = await _profileService.getAccount();
        await OfflineListCache.instance.save(
          userId: account.id,
          category: OfflineListCache.tasks,
          entries: rows,
        );
        await _tokenStorage.rememberVerifiedUser(account.id);
      } catch (cacheError) {
        // Yerel yazma hatası, online listenin açılmasını engellemez.
        debugPrint('Tasks önbelleğe yazılamadı: $cacheError');
      }
      return TaskListResult(tasks: items, isOffline: false);
    } on DioException catch (error) {
      if (!_isConnectionFailure(error)) rethrow;
      try {
        final userId = await _tokenStorage.getFreshVerifiedUserId();
        if (userId != null) {
          final cached = await OfflineListCache.instance.read(
            userId: userId,
            category: OfflineListCache.tasks,
          );
          if (cached != null) {
            final age = DateTime.now().toUtc().difference(
              cached.cachedAt.toUtc(),
            );
            if (!age.isNegative && age <= const Duration(days: 7)) {
              return TaskListResult(
                tasks: cached.entries
                    .map(TaskItem.fromJson)
                    .toList(growable: false),
                isOffline: true,
                cachedAt: cached.cachedAt,
              );
            }
          }
        }
      } catch (cacheError) {
        debugPrint('Tasks önbellekten okunamadı: $cacheError');
      }
      rethrow;
    }
  }

  static bool _isConnectionFailure(DioException error) =>
      error.type == DioExceptionType.connectionError ||
      error.type == DioExceptionType.connectionTimeout ||
      error.type == DioExceptionType.receiveTimeout ||
      error.type == DioExceptionType.sendTimeout;

  Future<List<TodayTask>> getTodayTasks() async {
    final response = await _apiClient.dio.get('/tasks/today');

    return (response.data as List)
        .map(
          (item) => TodayTask.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

  Future<TaskItem> createTask({
    required String title,
    String? description,
    String? timeOfDay,
    DateTime? startDate,
    DateTime? endDate,
    List<int>? daysOfWeek,
  }) async {
    final response = await _apiClient.dio.post(
      '/tasks',
      data: {
        'title': title,
        'description': description,
        'time_of_day': timeOfDay,
        'start_date': startDate != null ? _dateOnly(startDate) : null,
        'end_date': endDate != null ? _dateOnly(endDate) : null,
        'days_of_week': daysOfWeek,
      },
    );

    final task = TaskItem.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );

    await _syncRemindersSafely();

    return task;
  }

  Future<TaskItem> updateTask({
    required String taskId,
    required String title,
    String? description,
    String? timeOfDay,
    DateTime? startDate,
    DateTime? endDate,
    List<int>? daysOfWeek,
    required bool isActive,
  }) async {
    final response = await _apiClient.dio.put(
      '/tasks/$taskId',
      data: {
        'title': title,
        'description': description,
        'time_of_day': timeOfDay,
        'start_date': startDate != null ? _dateOnly(startDate) : null,
        'end_date': endDate != null ? _dateOnly(endDate) : null,
        'days_of_week': daysOfWeek,
        'is_active': isActive,
      },
    );

    final task = TaskItem.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );

    await _syncRemindersSafely();

    return task;
  }

  Future<void> deactivateTask(String taskId) async {
    await _apiClient.dio.delete('/tasks/$taskId');

    await _syncRemindersSafely();
  }

  Future<TodayTask> setTodayAction({
    required String taskId,
    required String status,
    String? note,
  }) async {
    final response = await _apiClient.dio.post(
      '/tasks/$taskId/today/action',
      data: {'status': status, 'note': note},
    );

    final task = TodayTask.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );

    await _syncRemindersSafely();

    return task;
  }
}
