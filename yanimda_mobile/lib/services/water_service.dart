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

  Future<void> deleteEntry(String entryId) async {
    await _apiClient.dio.delete('/water/$entryId');
  }
}
