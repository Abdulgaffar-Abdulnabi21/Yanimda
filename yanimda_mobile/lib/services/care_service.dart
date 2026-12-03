import 'api_client.dart';

/// All care operations go through the authenticated API; no caregiver can
/// switch a patient ID to bypass backend permission checks.
class CareService {
  final ApiClient _api = ApiClient();

  Map<String, dynamic> _object(dynamic value) =>
      Map<String, dynamic>.from(value as Map);

  List<Map<String, dynamic>> _objects(dynamic value) =>
      (value as List).map((item) => _object(item)).toList();

  Future<List<Map<String, dynamic>>> myLinks() async =>
      _objects((await _api.dio.get('/care/links')).data);

  Future<List<Map<String, dynamic>>> myPatients() async =>
      _objects((await _api.dio.get('/care/assigned')).data);

  Future<List<Map<String, dynamic>>> myCheckins() async =>
      _objects((await _api.dio.get('/care/checkins')).data);

  Future<List<Map<String, dynamic>>> myRequests() async =>
      _objects((await _api.dio.get('/care/requests')).data);

  Future<List<Map<String, dynamic>>> patientCheckins(String id) async =>
      _objects((await _api.dio.get('/care/assigned/$id/checkins')).data);

  Future<List<Map<String, dynamic>>> patientRequests(String id) async =>
      _objects((await _api.dio.get('/care/assigned/$id/requests')).data);

  Future<Map<String, dynamic>> createInvitation(
    Map<String, bool> permissions,
  ) async => _object(
    (await _api.dio.post(
      '/care/invitations',
      data: {'permissions': permissions},
    )).data,
  );

  Future<void> acceptInvitation(String code) async {
    await _api.dio.post(
      '/care/invitations/accept',
      data: {'code': code.trim()},
    );
  }

  Future<void> updatePermissions(
    String id,
    Map<String, bool> permissions,
  ) async {
    await _api.dio.put('/care/links/$id/permissions', data: permissions);
  }

  Future<void> unlink(String id) async {
    await _api.dio.delete('/care/links/$id');
  }

  Future<void> sendCheckin(String state, {String? note}) async {
    await _api.dio.post(
      '/care/checkins',
      data: {'status': state, 'note': note},
    );
  }

  Future<void> requestHelp(String kind, {String? note}) async {
    await _api.dio.post('/care/requests', data: {'kind': kind, 'note': note});
  }

  Future<void> updateMyRequest(String id, String state) async {
    await _api.dio.patch('/care/requests/$id', data: {'status': state});
  }

  Future<void> updatePatientRequest(
    String patientId,
    String id,
    String state,
  ) async {
    await _api.dio.patch(
      '/care/assigned/$patientId/requests/$id',
      data: {'status': state},
    );
  }
}
