import 'api_client.dart';

class CareSafetyService {
  final ApiClient _api = ApiClient();

  Map<String, dynamic> _object(dynamic data) =>
      Map<String, dynamic>.from(data as Map);

  Future<List<Map<String, dynamic>>> contacts() async {
    final response = await _api.dio.get('/care/safety/contacts');
    return (response.data as List).map((entry) => _object(entry)).toList();
  }

  Future<Map<String, dynamic>> settings() async =>
      _object((await _api.dio.get('/care/safety/settings')).data);

  Future<void> addContact({
    required String name,
    required String phone,
    String? relation,
    required bool isPrimary,
  }) async {
    await _api.dio.post(
      '/care/safety/contacts',
      data: {
        'name': name,
        'phone': phone,
        'relation': relation,
        'is_primary': isPrimary,
      },
    );
  }

  Future<void> editContact({
    required String id,
    required String name,
    required String phone,
    String? relation,
    required bool isPrimary,
  }) async {
    await _api.dio.put(
      '/care/safety/contacts/$id',
      data: {
        'name': name,
        'phone': phone,
        'relation': relation,
        'is_primary': isPrimary,
      },
    );
  }

  Future<void> deleteContact(String id) async {
    await _api.dio.delete('/care/safety/contacts/$id');
  }

  Future<void> updateReminder({
    required bool enabled,
    required int hour,
    required int minute,
  }) async {
    String two(int x) => x.toString().padLeft(2, '0');
    await _api.dio.put(
      '/care/safety/settings',
      data: {
        'reminder_enabled': enabled,
        'reminder_time': '${two(hour)}:${two(minute)}:00',
      },
    );
  }
}
