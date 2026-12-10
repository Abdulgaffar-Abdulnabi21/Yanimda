import '../models/water_models.dart';
import 'api_client.dart';

class WaterService {
  final ApiClient _apiClient = ApiClient();

  Future<TodayWater> getTodayWater() async {
    final response = await _apiClient.dio.get('/water/today');

    return TodayWater.fromJson(Map<String, dynamic>.from(response.data as Map));
  }

  Future<WaterEntry> addWater({required int amountMl}) async {
    final response = await _apiClient.dio.post(
      '/water',
      data: {'amount_ml': amountMl},
    );

    return WaterEntry.fromJson(Map<String, dynamic>.from(response.data as Map));
  }

  Future<int?> getDailyGoal() async {
    final response = await _apiClient.dio.get('/water/preferences');
    return (response.data as Map)['daily_goal_ml'] as int?;
  }

  Future<void> setDailyGoal(int? goal) async {
    await _apiClient.dio.put('/water/preferences',data: {'daily_goal_ml': goal});
  }

  Future<List<Map<String,dynamic>>> getHistory({int days=30}) async {
    final response = await _apiClient.dio.get('/water/history',queryParameters:{'days':days});
    return (response.data as List)
        .map((e) => Map<String,dynamic>.from(e as Map)).toList();
  }

  Future<void> deleteEntry(String entryId) async {
    await _apiClient.dio.delete('/water/$entryId');
  }
}
