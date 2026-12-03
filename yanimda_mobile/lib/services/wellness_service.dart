import 'package:flutter/foundation.dart';

import '../models/wellness_models.dart';
import 'api_client.dart';

class WellnessService {
  // Notifies the dashboard after save/delete, without coupling the screens.
  static final ValueNotifier<int> changeVersion = ValueNotifier<int>(0);

  final ApiClient _apiClient = ApiClient();

  String _dateOnly(DateTime date) =>
      '${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';

  Future<WellnessDay> getDay(DateTime day) async {
    final result = await _apiClient.dio.get(
      '/wellness/day',
      queryParameters: {'day': _dateOnly(day)},
    );
    return WellnessDay.fromJson(Map<String, dynamic>.from(result.data as Map));
  }

  Future<WellnessHistory> getHistory({int days = 7, DateTime? endDate}) async {
    final result = await _apiClient.dio.get(
      '/wellness/history',
      queryParameters: {
        'days': days,
        if (endDate != null) 'end_date': _dateOnly(endDate),
      },
    );
    return WellnessHistory.fromJson(
      Map<String, dynamic>.from(result.data as Map),
    );
  }

  Future<void> save({
    required WellnessKind kind,
    required Map<String, dynamic> payload,
    String? id,
  }) async {
    final path = '/wellness/${kind.endpoint}';
    if (id == null) {
      await _apiClient.dio.post(path, data: payload);
    } else {
      await _apiClient.dio.put('$path/$id', data: payload);
    }
    changeVersion.value++;
  }

  Future<void> delete(WellnessKind kind, String id) async {
    await _apiClient.dio.delete('/wellness/${kind.endpoint}/$id');
    changeVersion.value++;
  }
}
