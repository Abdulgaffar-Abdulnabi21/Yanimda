import '../models/today_models.dart';
import 'api_client.dart';

class TodayService {
  final ApiClient _apiClient = ApiClient();

  Future<TodayOverview> getToday() async {
    final response = await _apiClient.dio.get('/today');

    return TodayOverview.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  Future<TodayMedication> setMedicationAction({
    required String scheduleId,
    required String status,
    String? note,
  }) async {
    final response = await _apiClient.dio.post(
      '/today/medications/$scheduleId/action',
      data: {'status': status, 'note': note},
    );

    return TodayMedication.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }
}
