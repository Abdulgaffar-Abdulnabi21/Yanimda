enum WellnessKind { meal, activity, journal, vital }

extension WellnessKindView on WellnessKind {
  String get endpoint => switch (this) {
    WellnessKind.meal => 'meals',
    WellnessKind.activity => 'activities',
    WellnessKind.journal => 'journals',
    WellnessKind.vital => 'vitals',
  };

  String get title => switch (this) {
    WellnessKind.meal => 'Öğün',
    WellnessKind.activity => 'Aktivite',
    WellnessKind.journal => 'Günlük',
    WellnessKind.vital => 'Ölçüm',
  };
}

class WellnessEntry {
  final String id;
  final DateTime recordedAt;
  final Map<String, dynamic> data;

  const WellnessEntry({
    required this.id,
    required this.recordedAt,
    required this.data,
  });

  factory WellnessEntry.fromJson(Map<String, dynamic> json) {
    return WellnessEntry(
      id: json['id'] as String,
      recordedAt: DateTime.parse(json['recorded_at'] as String).toLocal(),
      data: json,
    );
  }

  String? field(String key) => data[key]?.toString();
}

class WellnessDay {
  final DateTime date;
  final List<WellnessEntry> meals;
  final List<WellnessEntry> activities;
  final List<WellnessEntry> journals;
  final List<WellnessEntry> vitals;
  final int activityTotalMinutes;

  const WellnessDay({
    required this.date,
    required this.meals,
    required this.activities,
    required this.journals,
    required this.vitals,
    required this.activityTotalMinutes,
  });

  factory WellnessDay.fromJson(Map<String, dynamic> json) {
    List<WellnessEntry> read(String key) => (json[key] as List)
        .map(
          (item) =>
              WellnessEntry.fromJson(Map<String, dynamic>.from(item as Map)),
        )
        .toList();

    return WellnessDay(
      date: DateTime.parse(json['date'] as String),
      meals: read('meals'),
      activities: read('activities'),
      journals: read('journals'),
      vitals: read('vitals'),
      activityTotalMinutes: json['activity_total_minutes'] as int,
    );
  }

  List<WellnessEntry> entries(WellnessKind kind) => switch (kind) {
    WellnessKind.meal => meals,
    WellnessKind.activity => activities,
    WellnessKind.journal => journals,
    WellnessKind.vital => vitals,
  };
}

class WellnessHistoryDay {
  final DateTime date;
  final int mealCount;
  final int activityCount;
  final int activityTotalMinutes;
  final int journalCount;
  final int vitalCount;

  const WellnessHistoryDay({
    required this.date,
    required this.mealCount,
    required this.activityCount,
    required this.activityTotalMinutes,
    required this.journalCount,
    required this.vitalCount,
  });

  factory WellnessHistoryDay.fromJson(Map<String, dynamic> json) {
    return WellnessHistoryDay(
      date: DateTime.parse(json['date'] as String),
      mealCount: json['meal_count'] as int,
      activityCount: json['activity_count'] as int,
      activityTotalMinutes: json['activity_total_minutes'] as int,
      journalCount: json['journal_count'] as int,
      vitalCount: json['vital_count'] as int,
    );
  }

  bool get hasEntries =>
      mealCount + activityCount + journalCount + vitalCount > 0;
}

class WellnessHistory {
  final DateTime startDate;
  final DateTime endDate;
  final List<WellnessHistoryDay> days;

  const WellnessHistory({
    required this.startDate,
    required this.endDate,
    required this.days,
  });

  factory WellnessHistory.fromJson(Map<String, dynamic> json) {
    return WellnessHistory(
      startDate: DateTime.parse(json['start_date'] as String),
      endDate: DateTime.parse(json['end_date'] as String),
      days: (json['days'] as List)
          .map(
            (item) => WellnessHistoryDay.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
    );
  }
}
