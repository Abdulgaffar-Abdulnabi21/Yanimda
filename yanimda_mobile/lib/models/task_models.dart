class TaskItem {
  final String id;
  final String userId;
  final String title;
  final String? description;
  final String? timeOfDay;
  final DateTime? startDate;
  final DateTime? endDate;
  final List<int>? daysOfWeek;
  final bool isActive;
  final DateTime createdAt;
  final DateTime updatedAt;

  TaskItem({
    required this.id,
    required this.userId,
    required this.title,
    required this.description,
    required this.timeOfDay,
    required this.startDate,
    required this.endDate,
    required this.daysOfWeek,
    required this.isActive,
    required this.createdAt,
    required this.updatedAt,
  });

  factory TaskItem.fromJson(Map<String, dynamic> json) {
    final rawDays = json['days_of_week'];

    return TaskItem(
      id: json['id'] as String,
      userId: json['user_id'] as String,
      title: json['title'] as String,
      description: json['description'] as String?,
      timeOfDay: json['time_of_day'] as String?,
      startDate: json['start_date'] != null
          ? DateTime.parse(json['start_date'] as String)
          : null,
      endDate: json['end_date'] != null
          ? DateTime.parse(json['end_date'] as String)
          : null,
      daysOfWeek: rawDays == null ? null : List<int>.from(rawDays as List),
      isActive: json['is_active'] as bool,
      createdAt: DateTime.parse(json['created_at'] as String),
      updatedAt: DateTime.parse(json['updated_at'] as String),
    );
  }
}

class TodayTask {
  final String taskId;
  final String title;
  final String? description;
  final String? timeOfDay;
  final String? logId;
  final String status;
  final DateTime? actionAt;
  final String? note;

  TodayTask({
    required this.taskId,
    required this.title,
    required this.description,
    required this.timeOfDay,
    required this.logId,
    required this.status,
    required this.actionAt,
    required this.note,
  });

  factory TodayTask.fromJson(Map<String, dynamic> json) {
    return TodayTask(
      taskId: json['task_id'] as String,
      title: json['title'] as String,
      description: json['description'] as String?,
      timeOfDay: json['time_of_day'] as String?,
      logId: json['log_id'] as String?,
      status: json['status'] as String,
      actionAt: json['action_at'] != null
          ? DateTime.parse(json['action_at'] as String)
          : null,
      note: json['note'] as String?,
    );
  }
}
