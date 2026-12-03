class WaterEntry {
  final String id;
  final int amountMl;
  final DateTime loggedAt;

  WaterEntry({
    required this.id,
    required this.amountMl,
    required this.loggedAt,
  });

  factory WaterEntry.fromJson(Map<String, dynamic> json) {
    return WaterEntry(
      id: json['id'] as String,
      amountMl: json['amount_ml'] as int,
      loggedAt: DateTime.parse(json['logged_at'] as String),
    );
  }
}

class TodayWater {
  final DateTime date;
  final int totalMl;
  final List<WaterEntry> entries;

  TodayWater({
    required this.date,
    required this.totalMl,
    required this.entries,
  });

  factory TodayWater.fromJson(Map<String, dynamic> json) {
    return TodayWater(
      date: DateTime.parse(json['date'] as String),
      totalMl: json['total_ml'] as int,
      entries: (json['entries'] as List)
          .map(
            (item) =>
                WaterEntry.fromJson(Map<String, dynamic>.from(item as Map)),
          )
          .toList(),
    );
  }
}
