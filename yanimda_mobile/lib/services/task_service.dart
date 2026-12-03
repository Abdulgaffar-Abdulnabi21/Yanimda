import '../models/task_models.dart';
import 'api_client.dart';
import 'reminder_sync_service.dart';

class TaskService {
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

  Future<List<TaskItem>> getTasks() async {
    final response = await _apiClient.dio.get('/tasks');

    return (response.data as List)
        .map(
          (item) => TaskItem.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();
  }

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
