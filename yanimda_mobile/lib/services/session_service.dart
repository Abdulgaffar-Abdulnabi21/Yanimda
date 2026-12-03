import 'package:dio/dio.dart';

import 'api_client.dart';
import 'token_storage.dart';

class SessionService {
  final ApiClient _apiClient = ApiClient();

  final TokenStorage _tokenStorage = TokenStorage();

  Future<bool> hasValidSession() async {
    final accessToken = await _tokenStorage.getAccessToken();

    final refreshToken = await _tokenStorage.getRefreshToken();

    if (accessToken == null && refreshToken == null) {
      return false;
    }

    try {
      final response = await _apiClient.dio.get('/auth/me');

      return response.statusCode == 200;
    } on DioException {
      return false;
    }
  }

  Future<void> logout() async {
    await _tokenStorage.clearTokens();
  }
}
